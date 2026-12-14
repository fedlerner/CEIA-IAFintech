// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {BaseTest} from "./Base.t.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";
import {Stablecoin18} from "./mocks/WeirdStablecoins.sol";

/// Tests de regresión de la re-auditoría de Gemini (hallazgos nuevos N-1 a N-3).
contract ReAuditTest is BaseTest {
    function _settleToken() internal {
        bytes32 r = token.SETTLER_ROLE();
        vm.startPrank(admin);
        token.grantRole(r, admin);
        token.settle();
        vm.stopPrank();
    }

    /// N-1: con el token ya liquidado, la campaña se cierra como fallida y devuelve los aportes.
    function test_N1_tokenLiquidadoCierraComoFallidaYDevuelve() public {
        _contribute(alice, 900_000 * USD);
        _settleToken();
        escrow.finalize(); // sin esperar el plazo
        assertEq(uint8(escrow.status()), uint8(CampaignEscrow.Status.Failed));
        vm.prank(alice);
        escrow.refund();
        assertEq(usd.balanceOf(alice), TARGET);
    }

    /// N-2: nadie puede dejar un remanente imposible de completar.
    function test_N2_noSePuedeDejarRemanenteInalcanzable() public {
        Stablecoin18 dai = new Stablecoin18();
        CampaignEscrow e =
            new CampaignEscrow(IERC20(address(dai)), token, club, 100_000e18, 100_000e18, 100e18, deadline);
        address carol = makeAddr("carol");
        bytes32 m = token.MINTER_ROLE();
        vm.startPrank(admin);
        token.grantRole(m, address(e));
        kyc.verify(carol);
        vm.stopPrank();
        address[3] memory who = [alice, bob, carol];
        for (uint256 i; i < 3; ++i) {
            dai.mint(who[i], 100_000e18);
            vm.prank(who[i]);
            dai.approve(address(e), type(uint256).max);
        }
        vm.prank(alice);
        e.contribute(99_000e18);
        vm.prank(bob);
        vm.expectRevert(CampaignEscrow.DustRemainder.selector);
        e.contribute(1_000e18 - 50); // dejaría 50 wei, menos de lo que cuesta 1 unidad de token
        vm.prank(carol);
        e.contribute(1_000e18); // la campaña se completa
        assertEq(e.raised(), 100_000e18);
    }

    function test_N2_objetivoMenorQueUnaUnidadDeTokenSeRechaza() public {
        Stablecoin18 dai = new Stablecoin18();
        vm.expectRevert(CampaignEscrow.InvalidParams.selector);
        new CampaignEscrow(IERC20(address(dai)), token, club, 50, 50, 100e18, deadline);
    }

    /// N-3: el club no puede retirar al propio contrato de custodia.
    function test_N3_noSeRetiraALaPropiaCustodia() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(club);
        vm.expectRevert(CampaignEscrow.InvalidRecipient.selector);
        escrow.withdrawProceeds(address(escrow));
        vm.prank(club);
        escrow.withdrawProceeds(club);
        assertEq(usd.balanceOf(club), 1_000_000 * USD);
    }

    /// Invariante con fuzzing: cualquier secuencia de dos aportes deja un remanente
    /// completable (cero o al menos una unidad mínima de token).
    function testFuzz_N2_remanenteSiempreCompletable(uint256 a, uint256 b) public {
        Stablecoin18 dai = new Stablecoin18();
        CampaignEscrow e = new CampaignEscrow(IERC20(address(dai)), token, club, 100_000e18, 1e18, 100e18, deadline);
        dai.mint(alice, 200_000e18);
        dai.mint(bob, 200_000e18);
        vm.prank(alice);
        dai.approve(address(e), type(uint256).max);
        vm.prank(bob);
        dai.approve(address(e), type(uint256).max);
        a = bound(a, 1, 200_000e18);
        b = bound(b, 1, 200_000e18);
        vm.prank(alice);
        try e.contribute(a) {} catch {}
        if (e.raised() < e.target()) {
            vm.prank(bob);
            try e.contribute(b) {} catch {}
        }
        uint256 left = e.target() - e.raised();
        assertTrue(left == 0 || left >= 100);
    }
}
