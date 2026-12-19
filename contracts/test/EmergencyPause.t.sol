// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {BaseTest} from "./Base.t.sol";
import {EmergencyPause} from "../src/EmergencyPause.sol";

/// @notice Pausa de emergencia (revisión de clases 7 y 8): frena aportes e informe de venta,
///         vence sola, no se puede encadenar y nunca bloquea retiros.
contract EmergencyPauseTest is BaseTest {
    function _pauseEscrow() internal {
        vm.prank(guardian);
        escrow.pause();
    }

    function test_soloElGuardianPausa() public {
        vm.expectRevert(EmergencyPause.OnlyGuardian.selector);
        vm.prank(admin);
        escrow.pause();
        vm.expectRevert(EmergencyPause.OnlyGuardian.selector);
        vm.prank(oracle);
        distributor.pause();
    }

    function test_pausaFrenaAportes() public {
        _pauseEscrow();
        assertTrue(escrow.isPaused());
        vm.expectRevert(EmergencyPause.EmergencyPaused.selector);
        vm.prank(alice);
        escrow.contribute(1_000 * USD);
    }

    function test_pausaVenceSola() public {
        _pauseEscrow();
        vm.warp(block.timestamp + escrow.PAUSE_DURATION());
        assertFalse(escrow.isPaused());
        _contribute(alice, 1_000 * USD);
        assertEq(escrow.raised(), 1_000 * USD);
    }

    function test_noSePuedeEncadenarPausas() public {
        _pauseEscrow();
        vm.expectRevert(EmergencyPause.PauseCooldown.selector);
        _pauseEscrow();
        // Al vencer, todavía falta el período de espera.
        vm.warp(block.timestamp + escrow.PAUSE_DURATION());
        vm.expectRevert(EmergencyPause.PauseCooldown.selector);
        _pauseEscrow();
        // Durante la espera se puede aportar.
        _contribute(alice, 1_000 * USD);
        vm.warp(block.timestamp + escrow.PAUSE_COOLDOWN());
        _pauseEscrow();
        assertTrue(escrow.isPaused());
    }

    function test_guardianLevantaLaPausa() public {
        _pauseEscrow();
        vm.prank(guardian);
        escrow.unpause();
        assertFalse(escrow.isPaused());
        _contribute(alice, 1_000 * USD);
        vm.expectRevert(EmergencyPause.NotPaused.selector);
        vm.prank(guardian);
        escrow.unpause();
    }

    function test_pausaNoBloqueaReembolsos() public {
        _contribute(alice, 100_000 * USD); // por debajo del mínimo
        vm.warp(deadline);
        escrow.finalize();
        _pauseEscrow();
        vm.prank(alice);
        escrow.refund();
        assertEq(usd.balanceOf(alice), TARGET);
    }

    function test_pausaNoBloqueaReclamoDeTokens() public {
        _contribute(alice, TARGET);
        escrow.finalize();
        _pauseEscrow();
        vm.prank(alice);
        escrow.claimTokens();
        assertEq(token.balanceOf(alice), TARGET * 1e18 / TOKEN_PRICE);
    }

    function test_pausaFrenaInformeDeVentaYDespuesSigue() public {
        _successfulCampaign(600_000 * USD, 400_000 * USD);
        vm.prank(guardian);
        distributor.pause();
        vm.expectRevert(EmergencyPause.EmergencyPaused.selector);
        vm.prank(oracle);
        distributor.reportSale(5_000_000 * USD, 0);
        assertFalse(token.settled());

        vm.warp(block.timestamp + distributor.PAUSE_DURATION());
        _reportSale(5_000_000 * USD, 0);
        assertTrue(token.settled());
    }

    function test_pausaNoBloqueaCobro() public {
        _successfulCampaign(600_000 * USD, 400_000 * USD);
        _reportSale(5_000_000 * USD, 0);
        vm.prank(guardian);
        distributor.pause();
        uint256 before = usd.balanceOf(alice);
        vm.prank(alice);
        uint256 paid = distributor.redeem();
        assertGt(paid, 0);
        assertEq(usd.balanceOf(alice), before + paid);
    }

    /// @notice El guardián puede demorar una operación como mucho `PAUSE_DURATION` por vez:
    ///         después de cada pausa hay una ventana de `PAUSE_COOLDOWN` sin pausa.
    function testFuzz_pausaSiempreDejaVentana(uint32 elapsed) public {
        _pauseEscrow();
        vm.warp(block.timestamp + elapsed);
        vm.prank(guardian);
        try escrow.pause() {} catch {}
        bool paused = escrow.isPaused();
        uint256 until = escrow.pausedUntil();
        // Si está pausada, vence a lo sumo PAUSE_DURATION después de ahora.
        if (paused) assertLe(until, block.timestamp + escrow.PAUSE_DURATION());
    }
}
