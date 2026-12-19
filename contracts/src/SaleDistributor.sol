// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {PlayerToken} from "./PlayerToken.sol";
import {KYCRegistry} from "./KYCRegistry.sol";
import {CampaignEscrow} from "./CampaignEscrow.sol";
import {EmergencyPause} from "./EmergencyPause.sol";

/// @title Distribución del producido de la venta del jugador
/// @notice 1. El oráculo del evento de venta (en producción, una multifirma con respaldo
///            documental) informa el precio y las deducciones, y el token se congela.
///         2. El club (o quien pague por él) deposita la parte de los tenedores,
///            (P - D) * alpha * recaudado / objetivo.
///         3. Cada inversor verificado retira lo suyo quemando sus tokens (patrón pull).
///         Equivale a `economics.liquidation.liquidate`.
///         Un guardián puede pausar el informe de venta (por ejemplo, ante un oráculo
///         comprometido) por un plazo acotado; `redeem` nunca se pausa.
contract SaleDistributor is AccessControl, ReentrancyGuard, EmergencyPause {
    using SafeERC20 for IERC20;

    bytes32 public constant SALE_ORACLE_ROLE = keccak256("SALE_ORACLE_ROLE");

    IERC20 public immutable stablecoin;
    PlayerToken public immutable token;
    CampaignEscrow public immutable escrow;
    KYCRegistry public immutable kyc;
    address public immutable club;

    bool public saleReported;
    bool public proceedsDeposited;
    uint256 public salePrice;
    uint256 public deductions;
    uint256 public holdersAmount;
    /// @notice Tokens emitidos más los reclamables al momento de la venta (N en la fórmula).
    uint256 public supplyAtSale;
    /// @notice Valor de liquidación V: unidades de stablecoin por token entero (1e18 unidades).
    uint256 public valuePerTokenWad;

    error AlreadyReported();
    error NotReported();
    error NotDeposited();
    error AlreadyDeposited();
    error MismatchedEscrow();
    error UnsupportedToken();
    error CampaignNotSucceeded();
    error DeductionsExceedPrice();
    error NothingToRedeem();
    error InvalidSale();
    error ZeroAddress();
    error NotVerified(address account);

    event SaleReported(uint256 salePrice, uint256 deductions, uint256 holdersAmount, uint256 valuePerTokenWad);
    event ProceedsDeposited(uint256 amount);
    event Redeemed(address indexed investor, uint256 tokens, uint256 payout);

    constructor(IERC20 stablecoin_, PlayerToken token_, CampaignEscrow escrow_, address club_, address admin) {
        if (
            address(stablecoin_) == address(0) || address(token_) == address(0) || address(escrow_) == address(0)
                || club_ == address(0) || admin == address(0)
        ) {
            revert ZeroAddress();
        }
        // G-H2: la custodia tiene que ser la de este mismo token, stablecoin y club.
        if (
            address(escrow_.token()) != address(token_) || address(escrow_.stablecoin()) != address(stablecoin_)
                || escrow_.club() != club_
        ) {
            revert MismatchedEscrow();
        }
        stablecoin = stablecoin_;
        token = token_;
        escrow = escrow_;
        kyc = token_.kyc();
        club = club_;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    /// @notice Informa la venta, fija lo que corresponde a los tenedores y congela el token.
    function reportSale(uint256 salePrice_, uint256 deductions_)
        external
        nonReentrant
        whenNotPaused
        onlyRole(SALE_ORACLE_ROLE)
    {
        if (saleReported) revert AlreadyReported();
        if (escrow.status() != CampaignEscrow.Status.Succeeded) revert CampaignNotSucceeded(); // G-H2
        if (deductions_ > salePrice_) revert DeductionsExceedPrice(); // G-B2
        uint256 supply = token.totalSupply() + escrow.unclaimedTokens();
        if (supply == 0) revert InvalidSale();

        // G-M4: si la campaña cerró por debajo del objetivo, los inversores tienen la parte
        // de alpha que efectivamente financiaron; el resto queda para el club.
        uint256 net = salePrice_ - deductions_;
        uint256 amount = net * token.alphaBps() * escrow.raised() / (10_000 * escrow.target());

        saleReported = true;
        salePrice = salePrice_;
        deductions = deductions_;
        holdersAmount = amount;
        supplyAtSale = supply;
        // G-I1: se parte de `amount` a propósito, para que el valor informado sea el que se paga.
        // slither-disable-next-line divide-before-multiply
        valuePerTokenWad = amount * 1e18 / supply;
        if (amount == 0) proceedsDeposited = true;
        emit SaleReported(salePrice_, deductions_, amount, valuePerTokenWad);

        token.settle();
    }

    /// @notice Deposita la parte de los tenedores desde la cuenta de quien llama: el club, su
    ///         nueva tesorería, un garante o el club comprador (G-M3). Solo se debita a
    ///         `msg.sender`, así que nadie puede mover fondos de otro (H-01).
    function depositProceeds() external nonReentrant {
        if (!saleReported) revert NotReported();
        if (proceedsDeposited) revert AlreadyDeposited();
        proceedsDeposited = true;
        emit ProceedsDeposited(holdersAmount);
        uint256 before = stablecoin.balanceOf(address(this));
        stablecoin.safeTransferFrom(msg.sender, address(this), holdersAmount);
        if (stablecoin.balanceOf(address(this)) - before != holdersAmount) revert UnsupportedToken(); // G-H1
    }

    /// @notice Quema los tokens del inversor (más los que nunca reclamó en la campaña) y le
    ///         paga su parte proporcional, redondeando hacia abajo. Exige KYC vigente: los
    ///         fondos de una cuenta revocada quedan retenidos hasta que se regularice.
    function redeem() external nonReentrant returns (uint256 payout) {
        if (!proceedsDeposited) revert NotDeposited();
        if (!kyc.isVerified(msg.sender)) revert NotVerified(msg.sender);
        uint256 unclaimed = escrow.consumeClaim(msg.sender);
        uint256 balance = token.balanceOf(msg.sender);
        uint256 total = balance + unclaimed;
        // Igualdad estricta intencional: es un saldo propio, no un balance manipulable.
        // slither-disable-next-line incorrect-equality
        if (total == 0) revert NothingToRedeem();
        payout = total * holdersAmount / supplyAtSale;
        emit Redeemed(msg.sender, total, payout);
        if (balance > 0) token.burnForSettlement(msg.sender, balance);
        if (payout > 0) stablecoin.safeTransfer(msg.sender, payout);
    }

    /// @dev El mismo guardián que la custodia: `GUARDIAN_ROLE` en el token.
    function _isGuardian(address account) internal view override returns (bool) {
        return token.hasRole(token.GUARDIAN_ROLE(), account);
    }
}
