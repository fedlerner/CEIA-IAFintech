// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {KYCRegistry} from "./KYCRegistry.sol";
import {PlayerToken} from "./PlayerToken.sol";
import {EmergencyPause} from "./EmergencyPause.sol";

/// @title Custodia de la campaña de financiamiento (todo o nada)
/// @notice Retiene los aportes hasta el cierre. Si se alcanza el mínimo, transfiere los
///         fondos al club y cada inversor reclama sus tokens; si no, cada inversor retira
///         su aporte. Equivale a `economics.campaign.Campaign`.
///         Un guardián puede pausar los aportes nuevos; los retiros nunca se pausan.
contract CampaignEscrow is ReentrancyGuard, EmergencyPause {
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
    /// @notice Tokens que le corresponden a cada inversor según su aporte acumulado.
    mapping(address => uint256) public tokensOwed;
    /// @notice Suma exacta de `tokensOwed` (G-M2: evita tokens fantasma por redondeo).
    uint256 public totalTokensOwed;
    bool public proceedsWithdrawn;

    error InvalidParams();
    error NotOpen();
    error DeadlinePassed();
    error CannotFinalizeYet();
    error NothingToClaim();
    error WrongStatus();
    error NotVerified(address account);
    error ZeroAddress();
    error Unauthorized();
    error UnsupportedToken();
    error ZeroTokens();
    error TokenAlreadySettled();
    error OnlyClub();
    error AlreadyWithdrawn();
    error DustRemainder();
    error InvalidRecipient();

    event Contributed(address indexed investor, uint256 amount);
    event Finalized(Status status, uint256 raised);
    event TokensClaimed(address indexed investor, uint256 tokens);
    event Refunded(address indexed investor, uint256 amount);
    event ClaimConsumed(address indexed investor, uint256 tokens);
    event ProceedsWithdrawn(address indexed recipient, uint256 amount);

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
        // N-2: el objetivo tiene que alcanzar para al menos una unidad mínima de token.
        if (target_ < _minStep(tokenPrice_)) revert InvalidParams();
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
    function contribute(uint256 amount) external nonReentrant whenNotPaused returns (uint256 accepted) {
        if (status != Status.Open) revert NotOpen();
        if (token.settled()) revert TokenAlreadySettled(); // G-H2
        // slither-disable-next-line timestamp
        if (block.timestamp >= deadline) revert DeadlinePassed();
        if (!kyc.isVerified(msg.sender)) revert NotVerified(msg.sender);
        uint256 remaining = target - raised;
        accepted = amount < remaining ? amount : remaining;
        if (accepted == 0) revert InvalidParams();
        // N-2: no se puede dejar un remanente tan chico que nadie pueda completarlo.
        uint256 left = remaining - accepted;
        if (left != 0 && left < _minStep(tokenPrice)) revert DustRemainder();

        uint256 newContribution = contributions[msg.sender] + accepted;
        uint256 newTokens = newContribution * 1e18 / tokenPrice;
        uint256 addedTokens = newTokens - tokensOwed[msg.sender];
        if (addedTokens == 0) revert ZeroTokens(); // G-M2: un aporte siempre debe dar tokens

        contributions[msg.sender] = newContribution;
        tokensOwed[msg.sender] = newTokens;
        totalTokensOwed += addedTokens;
        raised += accepted;
        emit Contributed(msg.sender, accepted);

        // G-H1: solo stablecoins estándar; si llega menos de lo transferido, se rechaza.
        uint256 before = stablecoin.balanceOf(address(this));
        stablecoin.safeTransferFrom(msg.sender, address(this), accepted);
        if (stablecoin.balanceOf(address(this)) - before != accepted) revert UnsupportedToken();
    }

    /// @notice Cierra la campaña al vencer el plazo, o antes si se llegó al objetivo.
    function finalize() external nonReentrant {
        if (status != Status.Open) revert NotOpen();
        // N-1: si el token ya se liquidó, la campaña no puede tener éxito (G-H2), pero se cierra
        // como fallida en el acto para que los inversores recuperen sus aportes.
        bool tokenSettled = token.settled();
        // slither-disable-next-line timestamp
        if (!tokenSettled && block.timestamp < deadline && raised < target) revert CannotFinalizeYet();

        bool success = !tokenSettled && raised >= minRaise;
        status = success ? Status.Succeeded : Status.Failed;
        if (success) unclaimedTokens = totalTokensOwed;
        emit Finalized(status, raised);
    }

    /// @notice Campaña exitosa: el club retira lo recaudado a la cuenta que indique (patrón
    ///         pull, G-M1). Así una cuenta del club bloqueada por el emisor de la stablecoin
    ///         no traba el cierre ni la emisión de tokens.
    function withdrawProceeds(address recipient) external nonReentrant {
        if (msg.sender != club) revert OnlyClub();
        if (status != Status.Succeeded) revert WrongStatus();
        if (proceedsWithdrawn) revert AlreadyWithdrawn();
        if (recipient == address(0) || recipient == address(this)) revert InvalidRecipient(); // N-3
        proceedsWithdrawn = true;
        emit ProceedsWithdrawn(recipient, raised);
        stablecoin.safeTransfer(recipient, raised);
    }

    /// @notice Campaña exitosa: emite al inversor los tokens que le corresponden.
    function claimTokens() external nonReentrant {
        if (status != Status.Succeeded) revert WrongStatus();
        uint256 tokens = tokensOwed[msg.sender];
        if (tokens == 0) revert NothingToClaim();
        tokensOwed[msg.sender] = 0;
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
        tokens = tokensOwed[investor];
        if (tokens == 0) return 0;
        tokensOwed[investor] = 0;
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

    /// @dev El guardián es quien tenga `GUARDIAN_ROLE` en el token (lo asigna su administrador).
    function _isGuardian(address account) internal view override returns (bool) {
        return token.hasRole(token.GUARDIAN_ROLE(), account);
    }

    /// @dev Menor aporte (en unidades de stablecoin) que da al menos una unidad mínima de token.
    function _minStep(uint256 price) private pure returns (uint256) {
        return (price + 1e18 - 1) / 1e18;
    }
}
