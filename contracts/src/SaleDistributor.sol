// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {PlayerToken} from "./PlayerToken.sol";
import {KYCRegistry} from "./KYCRegistry.sol";
import {CampaignEscrow} from "./CampaignEscrow.sol";

/// @title Distribución del producido de la venta del jugador
/// @notice 1. El oráculo del evento de venta (en producción, una multifirma con respaldo
///            documental) informa el precio y las deducciones, y el token se congela.
///         2. El club deposita la parte de los tenedores, (P - D) * alpha.
///         3. Cada inversor verificado retira lo suyo quemando sus tokens (patrón pull).
///         Equivale a `economics.liquidation.liquidate`.
contract SaleDistributor is AccessControl, ReentrancyGuard {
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
    error OnlyClub();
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
                || club_ == address(0)
        ) {
            revert ZeroAddress();
        }
        stablecoin = stablecoin_;
        token = token_;
        escrow = escrow_;
        kyc = token_.kyc();
        club = club_;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    /// @notice Informa la venta, fija lo que corresponde a los tenedores y congela el token.
    function reportSale(uint256 salePrice_, uint256 deductions_) external nonReentrant onlyRole(SALE_ORACLE_ROLE) {
        if (saleReported) revert AlreadyReported();
        uint256 supply = token.totalSupply() + escrow.unclaimedTokens();
        if (supply == 0) revert InvalidSale();

        uint256 net = salePrice_ > deductions_ ? salePrice_ - deductions_ : 0;
        uint256 alpha = token.alphaBps();
        uint256 amount = net * alpha / 10_000;

        saleReported = true;
        salePrice = salePrice_;
        deductions = deductions_;
        holdersAmount = amount;
        supplyAtSale = supply;
        valuePerTokenWad = net * alpha * 1e18 / (10_000 * supply);
        if (amount == 0) proceedsDeposited = true;
        emit SaleReported(salePrice_, deductions_, amount, valuePerTokenWad);

        token.settle();
    }

    /// @notice El club deposita la parte de los tenedores. Solo lo puede llamar el club y
    ///         solo desde su propia cuenta, así nadie más puede mover sus fondos.
    function depositProceeds() external nonReentrant {
        if (msg.sender != club) revert OnlyClub();
        if (!saleReported) revert NotReported();
        if (proceedsDeposited) revert AlreadyDeposited();
        proceedsDeposited = true;
        emit ProceedsDeposited(holdersAmount);
        stablecoin.safeTransferFrom(msg.sender, address(this), holdersAmount);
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
        if (balance > 0) token.burnFrom(msg.sender, balance);
        if (payout > 0) stablecoin.safeTransfer(msg.sender, payout);
    }
}
