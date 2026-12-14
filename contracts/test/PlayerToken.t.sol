// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {BaseTest} from "./Base.t.sol";
import {PlayerToken} from "../src/PlayerToken.sol";

contract PlayerTokenTest is BaseTest {
    function setUp() public override {
        super.setUp();
        _successfulCampaign(500_000 * USD, 500_000 * USD);
    }

    function test_transferenciaEntreVerificados() public {
        vm.prank(alice);
        token.transfer(bob, 1 ether);
        assertEq(token.balanceOf(bob), 500_001 ether);
    }

    function test_noSePuedeTransferirASinKYC() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(PlayerToken.NotVerified.selector, mallory));
        token.transfer(mallory, 1 ether);
    }

    function test_unaCuentaRevocadaNoPuedeTransferir() public {
        vm.prank(admin);
        kyc.revoke(alice);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(PlayerToken.NotVerified.selector, alice));
        token.transfer(bob, 1 ether);
    }

    function test_soloElMinterEmite() public {
        vm.prank(alice);
        vm.expectRevert();
        token.mint(alice, 1);
    }

    function test_alphaInvalido() public {
        vm.expectRevert(PlayerToken.InvalidAlpha.selector);
        new PlayerToken("X", "X", kyc, 10_001, admin);
    }
}
