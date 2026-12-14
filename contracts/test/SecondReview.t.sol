// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {BaseTest} from "./Base.t.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";
import {PlayerToken} from "../src/PlayerToken.sol";
import {SaleDistributor} from "../src/SaleDistributor.sol";
import {KYCRegistry} from "../src/KYCRegistry.sol";
import {MockStablecoin} from "./mocks/MockStablecoin.sol";
import {FeeStablecoin, BlacklistStablecoin, Stablecoin18} from "./mocks/WeirdStablecoins.sol";

/// Tests de regresión de la segunda revisión (Gemini). Cada uno reproduce el escenario del
/// hallazgo y verifica que ahora se comporta bien. Ver docs/05-riesgos.md, sección 5.2.4.
contract SecondReviewTest is BaseTest {
    function _escrowWith(IERC20 coin, uint256 target, uint256 minRaise, uint256 price)
        internal
        returns (CampaignEscrow e)
    {
        e = new CampaignEscrow(coin, token, club, target, minRaise, price, deadline);
        bytes32 minter = token.MINTER_ROLE();
        vm.prank(admin);
        token.grantRole(minter, address(e));
    }

    /// G-H1: una stablecoin con comisión por transferencia se rechaza en el primer aporte.
    function test_GH1_rechazaStablecoinConComision() public {
        FeeStablecoin fee = new FeeStablecoin();
        CampaignEscrow e = _escrowWith(IERC20(address(fee)), 100 * USD, 100 * USD, USD);
        fee.mint(alice, 100 * USD);
        vm.startPrank(alice);
        fee.approve(address(e), type(uint256).max);
        vm.expectRevert(CampaignEscrow.UnsupportedToken.selector);
        e.contribute(100 * USD);
        vm.stopPrank();
    }

    /// G-H2: no se puede informar la venta con la campaña abierta, ni aportar o cerrar después.
    function test_GH2_ventaSoloConCampaniaExitosa() public {
        vm.startPrank(admin);
        token.grantRole(token.MINTER_ROLE(), admin);
        token.mint(alice, 1_000 ether);
        vm.stopPrank();
        _contribute(bob, 900_000 * USD);
        vm.prank(oracle);
        vm.expectRevert(SaleDistributor.CampaignNotSucceeded.selector);
        distributor.reportSale(2_000_000 * USD, 0);
    }

    function test_GH2_noSeAportaYNoPuedeSerExitosaConTokenCongelado() public {
        vm.startPrank(admin);
        token.grantRole(token.SETTLER_ROLE(), admin);
        token.settle();
        vm.stopPrank();
        vm.prank(alice);
        vm.expectRevert(CampaignEscrow.TokenAlreadySettled.selector);
        escrow.contribute(USD);
        // Desde N-1 el cierre no revierte: la campaña queda fallida y nunca exitosa.
        escrow.finalize();
        assertEq(uint8(escrow.status()), uint8(CampaignEscrow.Status.Failed));
    }

    function test_GH2_distribuidorConCustodiaDeOtraCampania() public {
        MockStablecoin other = new MockStablecoin();
        CampaignEscrow e = new CampaignEscrow(other, token, club, 100 * USD, 100 * USD, USD, deadline);
        vm.expectRevert(SaleDistributor.MismatchedEscrow.selector);
        new SaleDistributor(usd, token, e, club, admin);
    }

    /// G-M1: con la cuenta del club bloqueada, la campaña cierra y el club retira a otra cuenta.
    function test_GM1_clubBloqueadoRetiraAOtraCuenta() public {
        BlacklistStablecoin bl = new BlacklistStablecoin();
        CampaignEscrow e = _escrowWith(IERC20(address(bl)), 100 * USD, 100 * USD, USD);
        bl.mint(alice, 100 * USD);
        vm.startPrank(alice);
        bl.approve(address(e), type(uint256).max);
        e.contribute(100 * USD);
        vm.stopPrank();
        bl.setBlocked(club, true);
        e.finalize();
        vm.prank(alice);
        e.claimTokens();
        assertEq(token.balanceOf(alice), 100 ether);

        address tesoreria = makeAddr("tesoreria");
        vm.prank(club);
        e.withdrawProceeds(tesoreria);
        assertEq(bl.balanceOf(tesoreria), 100 * USD);
        vm.prank(club);
        vm.expectRevert(CampaignEscrow.AlreadyWithdrawn.selector);
        e.withdrawProceeds(tesoreria);
    }

    function test_GM1_soloElClubRetira() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(alice);
        vm.expectRevert(CampaignEscrow.OnlyClub.selector);
        escrow.withdrawProceeds(alice);
    }

    /// G-M2: sin tokens fantasma por redondeo; al reclamar todos, no queda nada pendiente.
    function test_GM2_sinTokenFantasma() public {
        CampaignEscrow e = _escrowWith(usd, 3 * USD, 3 * USD, 3 * USD);
        address carol = makeAddr("carol");
        vm.prank(admin);
        kyc.verify(carol);
        usd.mint(carol, USD);
        address[3] memory who = [alice, bob, carol];
        for (uint256 i; i < 3; ++i) {
            vm.startPrank(who[i]);
            usd.approve(address(e), type(uint256).max);
            e.contribute(USD);
            vm.stopPrank();
        }
        e.finalize();
        for (uint256 i; i < 3; ++i) {
            vm.prank(who[i]);
            e.claimTokens();
        }
        assertEq(e.unclaimedTokens(), 0);
        assertEq(token.totalSupply(), e.totalTokensOwed());
    }

    /// G-M2: un aporte que no da tokens se rechaza.
    function test_GM2_rechazaAporteSinTokens() public {
        Stablecoin18 dai = new Stablecoin18();
        CampaignEscrow e = _escrowWith(IERC20(address(dai)), 100e18, 1, 100e18);
        dai.mint(alice, 99);
        vm.startPrank(alice);
        dai.approve(address(e), type(uint256).max);
        vm.expectRevert(CampaignEscrow.ZeroTokens.selector);
        e.contribute(99);
        vm.stopPrank();
    }

    /// G-M3: un tercero (garante, nueva tesorería) puede depositar desde su cuenta.
    function test_GM3_garanteDeposita() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(oracle);
        distributor.reportSale(2_000_000 * USD, 0);
        address garante = makeAddr("garante");
        usd.mint(garante, 2_000_000 * USD);
        vm.startPrank(garante);
        usd.approve(address(distributor), type(uint256).max);
        distributor.depositProceeds();
        vm.stopPrank();
        vm.prank(alice);
        assertEq(distributor.redeem(), 1_000_000 * USD);
    }

    /// G-M4: si se recaudó el 80 % del objetivo, los tenedores tienen el 80 % de alpha.
    function test_GM4_alphaProporcionalALoRecaudado() public {
        _deploy(2_000);
        _successfulCampaign(400_000 * USD, 400_000 * USD);
        _reportSale(5_000_000 * USD, 0);
        assertEq(distributor.holdersAmount(), 800_000 * USD); // 5 M × 20 % × 80 %
        assertEq(distributor.valuePerTokenWad(), 1 * USD); // US$ 1 por token: ni ganancia ni pérdida extra
    }

    /// G-B1: ningún constructor acepta un administrador nulo.
    function test_GB1_adminNulo() public {
        vm.expectRevert(KYCRegistry.ZeroAddress.selector);
        new KYCRegistry(address(0));
        vm.expectRevert(PlayerToken.ZeroAddress.selector);
        new PlayerToken("X", "X", kyc, 10_000, address(0));
        vm.expectRevert(SaleDistributor.ZeroAddress.selector);
        new SaleDistributor(usd, token, escrow, club, address(0));
    }

    /// G-B2: deducciones mayores al precio revierten en vez de liquidar en cero.
    function test_GB2_deduccionesMayoresAlPrecio() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.prank(oracle);
        vm.expectRevert(SaleDistributor.DeductionsExceedPrice.selector);
        distributor.reportSale(200_000 * USD, 5_000_000 * USD);
        assertFalse(token.settled());
    }

    /// G-B3: no se puede quemar antes de la liquidación, ni con el rol de liquidador.
    function test_GB3_noSeQuemaAntesDeLiquidar() public {
        _successfulCampaign(500_000 * USD, 500_000 * USD);
        vm.startPrank(admin);
        token.grantRole(token.SETTLER_ROLE(), admin);
        vm.expectRevert(PlayerToken.NotSettled.selector);
        token.burnForSettlement(alice, 1 ether);
        vm.stopPrank();
    }

    /// G-I1: el valor por token informado coincide con lo que se paga.
    function test_GI1_valorPorTokenCoherente() public {
        CampaignEscrow e = _escrowWith(usd, 1_000_000 * USD, 1, 2_000_000 * USD);
        SaleDistributor d = new SaleDistributor(usd, token, e, club, admin);
        vm.startPrank(admin);
        token.grantRole(token.SETTLER_ROLE(), address(d));
        d.grantRole(d.SALE_ORACLE_ROLE(), oracle);
        vm.stopPrank();
        vm.startPrank(alice);
        usd.approve(address(e), type(uint256).max);
        e.contribute(1_000_000 * USD);
        vm.stopPrank();
        e.finalize();
        vm.prank(oracle);
        d.reportSale(1, 0);
        assertEq(d.holdersAmount(), 1);
        assertEq(d.valuePerTokenWad(), d.holdersAmount() * 1e18 / d.supplyAtSale());
    }
}
