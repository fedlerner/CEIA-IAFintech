// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {BaseTest} from "./Base.t.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";

contract CampaignEscrowTest is BaseTest {
    /// Hito 1: campaña fallida con devolución de aportes.
    function test_campaniaFallidaDevuelveLosAportes() public {
        _contribute(alice, 500_000 * USD);
        _contribute(bob, 100_000 * USD);
        vm.warp(deadline);
        escrow.finalize();
        assertEq(uint8(escrow.status()), uint8(CampaignEscrow.Status.Failed));

        vm.prank(alice);
        escrow.refund();
        vm.prank(bob);
        escrow.refund();
        assertEq(usd.balanceOf(alice), TARGET);
        assertEq(usd.balanceOf(bob), TARGET);
        assertEq(usd.balanceOf(address(escrow)), 0);
        assertEq(token.totalSupply(), 0);
    }

    /// Hito 2: campaña exitosa con emisión de tokens.
    function test_campaniaExitosaEmiteTokens() public {
        _successfulCampaign(600_000 * USD, 300_000 * USD);
        assertEq(uint8(escrow.status()), uint8(CampaignEscrow.Status.Succeeded));
        vm.prank(club);
        escrow.withdrawProceeds(club);
        assertEq(usd.balanceOf(club), 900_000 * USD);
        assertEq(token.balanceOf(alice), 600_000 ether);
        assertEq(token.balanceOf(bob), 300_000 ether);
    }

    function test_cierreAnticipadoAlLlegarAlObjetivo() public {
        _contribute(alice, TARGET);
        escrow.finalize();
        assertEq(uint8(escrow.status()), uint8(CampaignEscrow.Status.Succeeded));
    }

    function test_noSePuedeCerrarAntesDeTiempoSinObjetivo() public {
        _contribute(alice, MIN_RAISE);
        vm.expectRevert(CampaignEscrow.CannotFinalizeYet.selector);
        escrow.finalize();
    }

    function test_aporteQueExcedeElObjetivoSeRecorta() public {
        _contribute(alice, 900_000 * USD);
        _contribute(bob, 500_000 * USD);
        assertEq(escrow.contributions(bob), 100_000 * USD);
        assertEq(usd.balanceOf(bob), TARGET - 100_000 * USD);
    }

    function test_rechazaInversorSinKYC() public {
        vm.expectRevert(abi.encodeWithSelector(CampaignEscrow.NotVerified.selector, mallory));
        _contribute(mallory, 1 * USD);
    }

    function test_rechazaAportesDespuesDelPlazo() public {
        vm.warp(deadline);
        vm.expectRevert(CampaignEscrow.DeadlinePassed.selector);
        _contribute(alice, 1 * USD);
    }

    function test_noSePuedeReclamarDosVeces() public {
        _successfulCampaign(600_000 * USD, 300_000 * USD);
        vm.prank(alice);
        vm.expectRevert(CampaignEscrow.NothingToClaim.selector);
        escrow.claimTokens();
    }

    function test_noHayDevolucionSiLaCampaniaFueExitosa() public {
        _successfulCampaign(600_000 * USD, 300_000 * USD);
        vm.prank(alice);
        vm.expectRevert(CampaignEscrow.WrongStatus.selector);
        escrow.refund();
    }

    function testFuzz_tokensProporcionalesAlAporte(uint256 a, uint256 b) public {
        a = bound(a, 1, TARGET - MIN_RAISE);
        b = bound(b, MIN_RAISE, TARGET - a);
        _successfulCampaign(a, b);
        assertEq(token.balanceOf(alice), a * 1e18 / TOKEN_PRICE);
        assertEq(token.balanceOf(bob), b * 1e18 / TOKEN_PRICE);
    }
}
