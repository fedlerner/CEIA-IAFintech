// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {PlayerToken} from "./PlayerToken.sol";

/// @title Distribución del producido de la venta del jugador
/// @notice El oráculo del evento de venta (en producción, una multifirma del club con
///         respaldo documental) informa el precio y las deducciones. El contrato cobra al
///         club la parte de los tenedores, (P - D) * alpha, congela el token y cada
///         inversor retira lo suyo quemando sus tokens (patrón pull).
///         Equivale a `economics.liquidation.liquidate`.
contract SaleDistributor is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    bytes32 public constant SALE_ORACLE_ROLE = keccak256("SALE_ORACLE_ROLE");

    IERC20 public immutable stablecoin;
    PlayerToken public immutable token;
    address public immutable club;

    bool public saleReported;
    uint256 public salePrice;
    uint256 public deductions;
    uint256 public holdersAmount;
    uint256 public supplyAtSale;
    /// @notice Valor de liquidación V: unidades de stablecoin por token entero (1e18 unidades).
    uint256 public valuePerTokenWad;

    error AlreadyReported();
    error NotReported();
    error NothingToRedeem();
    error InvalidSale();
    error ZeroAddress();

    event SaleReported(uint256 salePrice, uint256 deductions, uint256 holdersAmount, uint256 valuePerTokenWad);
    event Redeemed(address indexed investor, uint256 tokens, uint256 payout);

    constructor(IERC20 stablecoin_, PlayerToken token_, address club_, address admin) {
        if (address(stablecoin_) == address(0) || address(token_) == address(0) || club_ == address(0)) {
            revert ZeroAddress();
        }
        stablecoin = stablecoin_;
        token = token_;
        club = club_;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    /// @notice Informa la venta y cobra al club la parte de los tenedores.
    /// @dev El club debe haber aprobado `holdersAmount` de stablecoin a este contrato.
    function reportSale(uint256 salePrice_, uint256 deductions_) external nonReentrant onlyRole(SALE_ORACLE_ROLE) {
        if (saleReported) revert AlreadyReported();
        uint256 supply = token.totalSupply();
        if (supply == 0) revert InvalidSale();

        uint256 net = salePrice_ > deductions_ ? salePrice_ - deductions_ : 0;
        uint256 amount = net * token.alphaBps() / 10_000;

        saleReported = true;
        salePrice = salePrice_;
        deductions = deductions_;
        holdersAmount = amount;
        supplyAtSale = supply;
        valuePerTokenWad = amount * 1e18 / supply;
        emit SaleReported(salePrice_, deductions_, amount, valuePerTokenWad);

        token.settle();
        // El club aprueba de antemano el monto; el oráculo solo puede cobrar (P - D) * alpha.
        // forge-lint: disable-next-line(arbitrary-send-erc20)
        if (amount > 0) stablecoin.safeTransferFrom(club, address(this), amount);
    }

    /// @notice Quema todos los tokens del inversor y le paga su parte proporcional,
    ///         balance * holdersAmount / supplyAtSale, redondeando hacia abajo.
    function redeem() external nonReentrant returns (uint256 payout) {
        if (!saleReported) revert NotReported();
        uint256 balance = token.balanceOf(msg.sender);
        if (balance == 0) revert NothingToRedeem();
        payout = balance * holdersAmount / supplyAtSale;
        emit Redeemed(msg.sender, balance, payout);
        token.burnFrom(msg.sender, balance);
        if (payout > 0) stablecoin.safeTransfer(msg.sender, payout);
    }
}
