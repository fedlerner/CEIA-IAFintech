// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {Script, console} from "forge-std/Script.sol";
import {KYCRegistry} from "../src/KYCRegistry.sol";
import {PlayerToken} from "../src/PlayerToken.sol";
import {CampaignEscrow} from "../src/CampaignEscrow.sol";
import {SaleDistributor} from "../src/SaleDistributor.sol";
import {TestUSD} from "../src/demo/TestUSD.sol";
import {DemoFaucet} from "../src/demo/DemoFaucet.sol";

/// @notice Despliega la demo completa en una testnet. Quien firma queda como administrador,
///         club y oráculo de la venta (en producción serían cuentas distintas y multifirma).
///
/// Parámetros opcionales por variable de entorno: CAMPAIGN_DAYS (3), TARGET_USD (20000),
/// MIN_USD (10000), FAUCET_USD (10000), ALPHA_BPS (5000), PLAYER_NAME, PLAYER_SYMBOL.
contract DeployDemo is Script {
    uint256 internal constant USD = 1e6;

    struct Params {
        uint256 target;
        uint256 minRaise;
        uint256 faucetAmount;
        uint16 alphaBps;
        uint64 deadline;
        string name;
        string symbol;
    }

    function run() external {
        Params memory p = Params({
            target: vm.envOr("TARGET_USD", uint256(20_000)) * USD,
            minRaise: vm.envOr("MIN_USD", uint256(10_000)) * USD,
            faucetAmount: vm.envOr("FAUCET_USD", uint256(10_000)) * USD,
            alphaBps: uint16(vm.envOr("ALPHA_BPS", uint256(5_000))),
            deadline: uint64(block.timestamp + vm.envOr("CAMPAIGN_DAYS", uint256(3)) * 1 days),
            name: vm.envOr("PLAYER_NAME", string("Jugador Demo")),
            symbol: vm.envOr("PLAYER_SYMBOL", string("JDEMO"))
        });

        vm.startBroadcast();
        address admin = msg.sender;

        TestUSD usd = new TestUSD(admin);
        KYCRegistry kyc = new KYCRegistry(admin);
        PlayerToken token = new PlayerToken(p.name, p.symbol, kyc, p.alphaBps, admin);
        CampaignEscrow escrow = new CampaignEscrow(usd, token, admin, p.target, p.minRaise, 1 * USD, p.deadline);
        SaleDistributor distributor = new SaleDistributor(usd, token, escrow, admin, admin);
        DemoFaucet faucet = new DemoFaucet(kyc, usd, p.faucetAmount);

        token.grantRole(token.MINTER_ROLE(), address(escrow));
        token.grantRole(token.SETTLER_ROLE(), address(distributor));
        token.grantRole(token.GUARDIAN_ROLE(), admin);
        distributor.grantRole(distributor.SALE_ORACLE_ROLE(), admin);
        kyc.grantRole(kyc.KYC_OPERATOR_ROLE(), address(faucet));
        usd.grantRole(usd.MINTER_ROLE(), address(faucet));
        kyc.verify(admin);
        vm.stopBroadcast();

        string memory o = "deployment";
        vm.serializeUint(o, "chainId", block.chainid);
        vm.serializeAddress(o, "admin", admin);
        vm.serializeAddress(o, "stablecoin", address(usd));
        vm.serializeAddress(o, "kyc", address(kyc));
        vm.serializeAddress(o, "token", address(token));
        vm.serializeAddress(o, "escrow", address(escrow));
        vm.serializeAddress(o, "distributor", address(distributor));
        vm.serializeUint(o, "deadline", p.deadline);
        string memory json = vm.serializeAddress(o, "faucet", address(faucet));
        string memory path = string.concat(vm.projectRoot(), "/deployments/", vm.toString(block.chainid), ".json");
        vm.writeJson(json, path);
        console.log("Direcciones guardadas en", path);
    }
}
