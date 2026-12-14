// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {KYCRegistry} from "./KYCRegistry.sol";
import {PlayerToken} from "./PlayerToken.sol";

/// @title Custodia de la campaña de financiamiento (todo o nada)
/// @notice Retiene los aportes hasta el cierre. Si se alcanza el mínimo, transfiere los
///         fondos al club y cada inversor reclama sus tokens; si no, cada inversor retira
///         su aporte. Equivale a `economics.campaign.Campaign`.
contract CampaignEscrow is ReentrancyGuard {
    using SafeERC20 for IERC20;

    enum Status {
        Open,
        Succeeded,
        Failed
    }

    IERC20 public immutable stablecoin;
    PlayerToken public immutable token;
    KYCRegistry public immutable kyc;
    address public immutable club;
    uint256 public immutable target;
    uint256 public immutable minRaise;
    /// @notice Unidades de stablecoin por token entero (1e18 unidades del token).
    uint256 public immutable tokenPrice;
    uint64 public immutable deadline;

    Status public status;
    uint256 public raised;
    /// @notice Tokens que corresponden a aportes todavía no reclamados.
    uint256 public unclaimedTokens;
    mapping(address => uint256) public contributions;

    error InvalidParams();
    error NotOpen();
    error DeadlinePassed();
    error CannotFinalizeYet();
    error NothingToClaim();
    error WrongStatus();
    error NotVerified(address account);
    error ZeroAddress();
    error Unauthorized();

    event Contributed(address indexed investor, uint256 amount);
    event Finalized(Status status, uint256 raised);
    event TokensClaimed(address indexed investor, uint256 tokens);
    event Refunded(address indexed investor, uint256 amount);
    event ClaimConsumed(address indexed investor, uint256 tokens);

    constructor(
        IERC20 stablecoin_,
        PlayerToken token_,
        address club_,
        uint256 target_,
        uint256 minRaise_,
        uint256 tokenPrice_,
        uint64 deadline_
    ) {
        if (address(stablecoin_) == address(0) || address(token_) == address(0) || club_ == address(0)) {
            revert ZeroAddress();
        }
        // El plazo se mide en días: el margen de manipulación de block.timestamp es irrelevante.
        // slither-disable-next-line timestamp
        if (minRaise_ == 0 || minRaise_ > target_ || tokenPrice_ == 0 || deadline_ <= block.timestamp) {
            revert InvalidParams();
        }
        stablecoin = stablecoin_;
        token = token_;
        kyc = token_.kyc();
        club = club_;
        target = target_;
        minRaise = minRaise_;
        tokenPrice = tokenPrice_;
        deadline = deadline_;
    }

    /// @notice Aporta stablecoins. Si el aporte supera lo que falta, solo se toma el resto.
    function contribute(uint256 amount) external nonReentrant returns (uint256 accepted) {
        if (status != Status.Open) revert NotOpen();
        // slither-disable-next-line timestamp
        if (block.timestamp >= deadline) revert DeadlinePassed();
        if (!kyc.isVerified(msg.sender)) revert NotVerified(msg.sender);
        uint256 remaining = target - raised;
        accepted = amount < remaining ? amount : remaining;
        if (accepted == 0) revert InvalidParams();

        contributions[msg.sender] += accepted;
        raised += accepted;
        emit Contributed(msg.sender, accepted);
        stablecoin.safeTransferFrom(msg.sender, address(this), accepted);
    }

    /// @notice Cierra la campaña al vencer el plazo, o antes si se llegó al objetivo.
    function finalize() external nonReentrant {
        if (status != Status.Open) revert NotOpen();
        // slither-disable-next-line timestamp
        if (block.timestamp < deadline && raised < target) revert CannotFinalizeYet();

        bool success = raised >= minRaise;
        status = success ? Status.Succeeded : Status.Failed;
        if (success) unclaimedTokens = raised * 1e18 / tokenPrice;
        emit Finalized(status, raised);
        if (success) stablecoin.safeTransfer(club, raised);
    }

    /// @notice Campaña exitosa: emite al inversor los tokens que le corresponden.
    function claimTokens() external nonReentrant {
        if (status != Status.Succeeded) revert WrongStatus();
        uint256 amount = contributions[msg.sender];
        if (amount == 0) revert NothingToClaim();
        contributions[msg.sender] = 0;
        uint256 tokens = amount * 1e18 / tokenPrice;
        unclaimedTokens -= tokens;
        emit TokensClaimed(msg.sender, tokens);
        token.mint(msg.sender, tokens);
    }

    /// @notice Después de la venta, el contrato de distribución cobra en nombre del inversor
    ///         los tokens que nunca reclamó, para que no pierda su parte (hallazgo de la fase 5).
    /// @dev Solo lo puede llamar quien tenga el rol de liquidación del token, con el token
    ///      ya congelado. Devuelve 0 si no hay nada pendiente.
    function consumeClaim(address investor) external nonReentrant returns (uint256 tokens) {
        if (!token.hasRole(token.SETTLER_ROLE(), msg.sender)) revert Unauthorized();
        if (!token.settled()) revert WrongStatus();
        if (status != Status.Succeeded) return 0;
        uint256 amount = contributions[investor];
        if (amount == 0) return 0;
        contributions[investor] = 0;
        tokens = amount * 1e18 / tokenPrice;
        unclaimedTokens -= tokens;
        emit ClaimConsumed(investor, tokens);
    }

    /// @notice Campaña fallida: devuelve el aporte completo.
    function refund() external nonReentrant {
        if (status != Status.Failed) revert WrongStatus();
        uint256 amount = contributions[msg.sender];
        if (amount == 0) revert NothingToClaim();
        contributions[msg.sender] = 0;
        emit Refunded(msg.sender, amount);
        stablecoin.safeTransfer(msg.sender, amount);
    }
}
