// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

/// @title Pausa de emergencia acotada en el tiempo (cortacircuitos)
/// @notice Un guardián puede frenar las operaciones de entrada de fondos o de informe de la
///         venta ante un incidente (clase 7: cortacircuitos automáticos; clase 8: kill switch
///         exigido por RTS 6 / MiFID II). Para que el guardián no pueda retener a los
///         inversores, la pausa:
///         - nunca alcanza a los retiros (`refund`, `claimTokens`, `redeem`);
///         - vence sola a los `PAUSE_DURATION` y no se puede extender mientras está activa;
///         - exige `PAUSE_COOLDOWN` sin pausa antes de volver a pausar, así cualquier
///           operación pausada tiene siempre una ventana para ejecutarse.
/// @dev El contrato que hereda define quién es guardián con `_isGuardian`.
abstract contract EmergencyPause {
    uint64 public constant PAUSE_DURATION = 3 days;
    uint64 public constant PAUSE_COOLDOWN = 1 days;

    /// @notice Momento hasta el que rige la pausa (0 si nunca se pausó).
    uint64 public pausedUntil;

    error OnlyGuardian();
    error EmergencyPaused();
    error NotPaused();
    error PauseCooldown();

    event EmergencyPauseSet(address indexed guardian, uint64 until);
    event EmergencyPauseLifted(address indexed guardian);

    modifier whenNotPaused() {
        if (isPaused()) revert EmergencyPaused();
        _;
    }

    /// @notice Indica si la pausa está vigente.
    function isPaused() public view returns (bool) {
        // La pausa se mide en días: el margen de block.timestamp es irrelevante.
        // slither-disable-next-line timestamp
        return block.timestamp < pausedUntil;
    }

    /// @notice Activa la pausa por `PAUSE_DURATION`.
    function pause() external {
        if (!_isGuardian(msg.sender)) revert OnlyGuardian();
        // slither-disable-next-line timestamp
        if (pausedUntil != 0 && block.timestamp < uint256(pausedUntil) + PAUSE_COOLDOWN) revert PauseCooldown();
        uint64 until = uint64(block.timestamp) + PAUSE_DURATION;
        pausedUntil = until;
        emit EmergencyPauseSet(msg.sender, until);
    }

    /// @notice Levanta la pausa antes de que venza. El período de espera corre desde ahora.
    function unpause() external {
        if (!_isGuardian(msg.sender)) revert OnlyGuardian();
        if (!isPaused()) revert NotPaused();
        pausedUntil = uint64(block.timestamp);
        emit EmergencyPauseLifted(msg.sender);
    }

    function _isGuardian(address account) internal view virtual returns (bool);
}
