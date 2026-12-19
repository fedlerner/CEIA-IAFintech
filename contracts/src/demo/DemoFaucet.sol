// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {KYCRegistry} from "../KYCRegistry.sol";
import {TestUSD} from "./TestUSD.sol";

/// @title Canilla de la demo en testnet
/// @notice Reemplaza al operador de KYC solo para la demo: cualquiera se autoverifica y
///         recibe tUSD de prueba una vez. En producción el KYC lo hace un PSAV fuera de la
///         cadena (docs/01-marco-regulatorio.md).
contract DemoFaucet {
    KYCRegistry public immutable kyc;
    TestUSD public immutable usd;
    uint256 public immutable amountPerAccount;

    mapping(address => bool) public onboarded;

    event Onboarded(address indexed account, uint256 amount);

    error AlreadyOnboarded();

    constructor(KYCRegistry kyc_, TestUSD usd_, uint256 amountPerAccount_) {
        kyc = kyc_;
        usd = usd_;
        amountPerAccount = amountPerAccount_;
    }

    /// @notice Verifica a quien llama y le entrega tUSD de prueba. Una sola vez por cuenta.
    function onboard() external {
        if (onboarded[msg.sender]) revert AlreadyOnboarded();
        onboarded[msg.sender] = true;
        emit Onboarded(msg.sender, amountPerAccount);
        kyc.verify(msg.sender);
        usd.mint(msg.sender, amountPerAccount);
    }
}
