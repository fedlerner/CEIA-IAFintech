// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {Test} from "forge-std/Test.sol";
import {DeployDemo} from "../script/DeployDemo.s.sol";
import {KYCRegistry} from "../src/KYCRegistry.sol";
import {TestUSD} from "../src/demo/TestUSD.sol";
import {DemoFaucet} from "../src/demo/DemoFaucet.sol";

/// @notice Contratos que solo existen para la demo en testnet.
contract DemoFaucetTest is Test {
    KYCRegistry internal kyc;
    TestUSD internal usd;
    DemoFaucet internal faucet;
    address internal admin = makeAddr("admin");
    address internal visitor = makeAddr("visitor");

    function setUp() public {
        kyc = new KYCRegistry(admin);
        usd = new TestUSD(admin);
        faucet = new DemoFaucet(kyc, usd, 10_000e6);
        vm.startPrank(admin);
        kyc.grantRole(kyc.KYC_OPERATOR_ROLE(), address(faucet));
        usd.grantRole(usd.MINTER_ROLE(), address(faucet));
        vm.stopPrank();
    }

    function test_onboardVerificaYEntregaFondosUnaSolaVez() public {
        vm.prank(visitor);
        faucet.onboard();
        assertTrue(kyc.isVerified(visitor));
        assertEq(usd.balanceOf(visitor), 10_000e6);

        vm.prank(visitor);
        vm.expectRevert(DemoFaucet.AlreadyOnboarded.selector);
        faucet.onboard();
    }

    function test_soloLosMintersEmitenTestUSD() public {
        vm.prank(visitor);
        vm.expectRevert();
        usd.mint(visitor, 1);
    }
}
