// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {KYCRegistry} from "./KYCRegistry.sol";

/// @title Token de participación sobre el pase de un jugador
/// @notice Un contrato por jugador. Solo pueden tenerlo direcciones verificadas (KYC).
///         Una vez liquidada la venta, el token queda congelado: solo se puede quemar.
contract PlayerToken is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant SETTLER_ROLE = keccak256("SETTLER_ROLE");
    /// @notice Guardián de la pausa de emergencia de la custodia y de la distribución.
    bytes32 public constant GUARDIAN_ROLE = keccak256("GUARDIAN_ROLE");

    KYCRegistry public immutable kyc;
    /// @notice Porcentaje del pase tokenizado (alpha), en puntos básicos (10_000 = 100 %).
    uint16 public immutable alphaBps;
    bool public settled;

    error NotVerified(address account);
    error TokenSettled();
    error InvalidAlpha();
    error ZeroAddress();
    error NotSettled();

    event Settled();

    constructor(string memory name_, string memory symbol_, KYCRegistry kyc_, uint16 alphaBps_, address admin)
        ERC20(name_, symbol_)
    {
        if (address(kyc_) == address(0) || admin == address(0)) revert ZeroAddress();
        if (alphaBps_ == 0 || alphaBps_ > 10_000) revert InvalidAlpha();
        kyc = kyc_;
        alphaBps = alphaBps_;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) {
        _mint(to, amount);
    }

    /// @notice Congela las transferencias. Lo llama el contrato de distribución al liquidar.
    function settle() external onlyRole(SETTLER_ROLE) {
        settled = true;
        emit Settled();
    }

    /// @notice Quema tokens en la liquidación. Solo con el token ya congelado (G-B3).
    function burnForSettlement(address account, uint256 amount) external onlyRole(SETTLER_ROLE) {
        if (!settled) revert NotSettled();
        _burn(account, amount);
    }

    /// @dev Toda transferencia o emisión exige destinatario verificado. Después de la
    ///      liquidación solo se permite quemar.
    function _update(address from, address to, uint256 value) internal override {
        if (to != address(0)) {
            if (settled) revert TokenSettled();
            if (!kyc.isVerified(to)) revert NotVerified(to);
            if (from != address(0) && !kyc.isVerified(from)) revert NotVerified(from);
        }
        super._update(from, to, value);
    }
}
