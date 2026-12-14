// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {BaseTest} from "./Base.t.sol";
import {PlayerToken} from "../src/PlayerToken.sol";
import {SaleDistributor} from "../src/SaleDistributor.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";

contract SaleDistributorTest is BaseTest {
    /// Hito 3: venta con distribución proporcional. Ejemplo base de la hoja de ruta:
    /// venta en US$ 2.000.000 sin deducciones, cada token vale US$ 2.
    function test_ejemploBaseVentaConDistribucionProporcional() public {
        _successfulCampaign(100 * USD, 999_900 * USD);
        _reportSale(2_000_000 * USD, 0);

        assertEq(distributor.valuePerTokenWad(), 2 * USD);
        vm.prank(alice);
        assertEq(distributor.redeem(), 200 * USD);
        vm.prank(bob);
        assertEq(distributor.redeem(), 1_999_800 * USD);
        assertEq(token.totalSupply(), 0);
        assertEq(usd.balanceOf(address(distributor)), 0);
    }

    /// Misma fórmula que la simulación en Python: V = (P - D) * alpha / N.
    function test_formulaConDeduccionesYAlphaParcial() public {
        _deploy(4_000); // alpha = 40 %
        _successfulCampaign(200_000 * USD, 700_000 * USD);
        uint256 p = 2_000_000 * USD;
        uint256 d = 420_000 * USD;
        _reportSale(p, d);

        uint256 holders = (p - d) * 4_000 / 10_000;
        assertEq(distributor.holdersAmount(), holders);
        vm.prank(alice);
        uint256 payout = distributor.redeem();
        assertEq(payout, holders * 200_000 / 900_000);
    }

    function test_ventaPorDebajoDelAporteGeneraPerdida() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        _reportSale(500_000 * USD, 0);
        vm.prank(alice);
        assertEq(distributor.redeem(), 250_000 * USD);
    }

    function test_deduccionesMayoresAlPrecioNoCobranAlClub() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        _reportSale(10 * USD, 50 * USD);
        assertEq(distributor.holdersAmount(), 0);
        vm.prank(alice);
        assertEq(distributor.redeem(), 0);
    }

    function test_tokenCongeladoDespuesDeLaVenta() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        _reportSale(2_000_000 * USD, 0);
        vm.prank(alice);
        vm.expectRevert(PlayerToken.TokenSettled.selector);
        token.transfer(bob, 1);
    }

    function test_soloElOraculoInformaLaVenta() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        bytes32 role = distributor.SALE_ORACLE_ROLE();
        vm.prank(club);
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, club, role));
        distributor.reportSale(1, 0);
    }

    function test_noSePuedeInformarDosVeces() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        _reportSale(2_000_000 * USD, 0);
        vm.prank(oracle);
        vm.expectRevert(SaleDistributor.AlreadyReported.selector);
        distributor.reportSale(1, 0);
    }

    function test_noSePuedeRetirarAntesDeLaVenta() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(alice);
        vm.expectRevert(SaleDistributor.NotDeposited.selector);
        distributor.redeem();
    }

    // ---- Hallazgos de la auditoría (fase 5) ----

    /// H-01: el oráculo no puede mover fondos del club; solo el club deposita.
    function test_soloElClubDepositaYNoAntesDelInforme() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(club);
        vm.expectRevert(SaleDistributor.NotReported.selector);
        distributor.depositProceeds();

        vm.prank(oracle);
        distributor.reportSale(2_000_000 * USD, 0);
        vm.prank(oracle);
        vm.expectRevert(SaleDistributor.OnlyClub.selector);
        distributor.depositProceeds();

        vm.prank(alice);
        vm.expectRevert(SaleDistributor.NotDeposited.selector);
        distributor.redeem();
    }

    /// H-02: un inversor que no reclamó sus tokens antes de la venta igual cobra su parte.
    function test_inversorQueNoReclamoCobraIgual() public {
        _contribute(alice, 100 * USD);
        _contribute(bob, 999_900 * USD);
        vm.warp(deadline);
        escrow.finalize();
        vm.prank(bob);
        escrow.claimTokens(); // alice no reclama

        _reportSale(2_000_000 * USD, 0);
        assertEq(distributor.supplyAtSale(), 1_000_000 ether);
        vm.prank(alice);
        assertEq(distributor.redeem(), 200 * USD);
        vm.prank(bob);
        assertEq(distributor.redeem(), 1_999_800 * USD);
        assertEq(usd.balanceOf(address(distributor)), 0);

        vm.prank(alice);
        vm.expectRevert(SaleDistributor.NothingToRedeem.selector);
        distributor.redeem();
    }

    function test_reclamarTokensDespuesDeLaVentaRevierte() public {
        _contribute(alice, 500_000 * USD);
        _contribute(bob, 500_000 * USD);
        vm.warp(deadline);
        escrow.finalize();
        _reportSale(2_000_000 * USD, 0);
        vm.prank(alice);
        vm.expectRevert(PlayerToken.TokenSettled.selector);
        escrow.claimTokens();
    }

    function test_soloElLiquidadorConsumeReclamos() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(alice);
        vm.expectRevert(CampaignEscrow.Unauthorized.selector);
        escrow.consumeClaim(alice);
    }

    /// H-03: una cuenta con KYC revocado no cobra hasta regularizarse (prevención de lavado).
    function test_cuentaRevocadaNoCobraHastaRegularizarse() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        _reportSale(2_000_000 * USD, 0);
        vm.prank(admin);
        kyc.revoke(alice);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(SaleDistributor.NotVerified.selector, alice));
        distributor.redeem();

        vm.prank(admin);
        kyc.verify(alice);
        vm.prank(alice);
        assertEq(distributor.redeem(), 1_000_000 * USD);
    }

    /// La suma de lo pagado nunca supera lo que el club depositó para los tenedores.
    function testFuzz_pagosNoSuperanLoDistribuible(uint256 a, uint256 b, uint256 price) public {
        a = bound(a, 1, TARGET - MIN_RAISE);
        b = bound(b, MIN_RAISE, TARGET - a);
        price = bound(price, 0, 1e9 * USD);
        _successfulCampaign(a, b);
        _reportSale(price, 0);
        vm.prank(alice);
        uint256 pa = distributor.redeem();
        vm.prank(bob);
        uint256 pb = distributor.redeem();
        assertLe(pa + pb, distributor.holdersAmount());
        assertLe(distributor.holdersAmount() - (pa + pb), 2); // a lo sumo 1 unidad por inversor
    }
}
