// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {Test} from "forge-std/Test.sol";
import {KYCRegistry} from "../src/KYCRegistry.sol";
import {PlayerToken} from "../src/PlayerToken.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";
import {SaleDistributor} from "../src/SaleDistributor.sol";
import {MockStablecoin} from "./mocks/MockStablecoin.sol";

/// @notice Despliegue común: ejemplo base de la hoja de ruta (US$ 1.000.000, tokens a US$ 1).
abstract contract BaseTest is Test {
    uint256 internal constant USD = 1e6; // 6 decimales
    uint256 internal constant TARGET = 1_000_000 * USD;
    uint256 internal constant MIN_RAISE = 800_000 * USD;
    uint256 internal constant TOKEN_PRICE = 1 * USD;

    address internal admin = makeAddr("admin");
    address internal club = makeAddr("club");
    address internal oracle = makeAddr("oracle");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal mallory = makeAddr("mallory"); // sin KYC
    address internal guardian = makeAddr("guardian");

    MockStablecoin internal usd;
    KYCRegistry internal kyc;
    PlayerToken internal token;
    CampaignEscrow internal escrow;
    SaleDistributor internal distributor;
    uint64 internal deadline;

    function setUp() public virtual {
        _deploy(10_000);
    }

    function _deploy(uint16 alphaBps) internal {
        deadline = uint64(block.timestamp + 30 days);
        usd = new MockStablecoin();
        kyc = new KYCRegistry(admin);
        token = new PlayerToken("Jugador X", "JUGX", kyc, alphaBps, admin);
        escrow = new CampaignEscrow(usd, token, club, TARGET, MIN_RAISE, TOKEN_PRICE, deadline);
        distributor = new SaleDistributor(usd, token, escrow, club, admin);

        vm.startPrank(admin);
        token.grantRole(token.MINTER_ROLE(), address(escrow));
        token.grantRole(token.SETTLER_ROLE(), address(distributor));
        token.grantRole(token.GUARDIAN_ROLE(), guardian);
        distributor.grantRole(distributor.SALE_ORACLE_ROLE(), oracle);
        kyc.verify(alice);
        kyc.verify(bob);
        vm.stopPrank();

        for (uint256 i; i < 2; ++i) {
            address inv = i == 0 ? alice : bob;
            usd.mint(inv, TARGET);
            vm.prank(inv);
            usd.approve(address(escrow), type(uint256).max);
        }
        usd.mint(mallory, TARGET);
        vm.prank(mallory);
        usd.approve(address(escrow), type(uint256).max);
    }

    function _contribute(address who, uint256 amount) internal {
        vm.prank(who);
        escrow.contribute(amount);
    }

    function _successfulCampaign(uint256 aliceAmt, uint256 bobAmt) internal {
        _contribute(alice, aliceAmt);
        _contribute(bob, bobAmt);
        vm.warp(deadline);
        escrow.finalize();
        vm.prank(alice);
        escrow.claimTokens();
        vm.prank(bob);
        escrow.claimTokens();
    }

    function _reportSale(uint256 price, uint256 deductions) internal {
        vm.prank(oracle);
        distributor.reportSale(price, deductions);
        if (!distributor.proceedsDeposited()) {
            uint256 owed = distributor.holdersAmount();
            usd.mint(club, owed);
            vm.startPrank(club);
            usd.approve(address(distributor), owed);
            distributor.depositProceeds();
            vm.stopPrank();
        }
    }
}
