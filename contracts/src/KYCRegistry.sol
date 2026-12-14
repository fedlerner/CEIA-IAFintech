// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title Registro de usuarios verificados (KYC)
/// @notice La verificación de identidad ocurre fuera de la cadena; un operador habilitado
///         registra acá el resultado. Solo las direcciones verificadas pueden tener tokens.
contract KYCRegistry is AccessControl {
    bytes32 public constant KYC_OPERATOR_ROLE = keccak256("KYC_OPERATOR_ROLE");

    mapping(address => bool) private _verified;

    event Verified(address indexed account);
    event Revoked(address indexed account);

    error ZeroAddress();

    constructor(address admin) {
        if (admin == address(0)) revert ZeroAddress(); // G-B1
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(KYC_OPERATOR_ROLE, admin);
    }

    function verify(address account) external onlyRole(KYC_OPERATOR_ROLE) {
        _verified[account] = true;
        emit Verified(account);
    }

    function revoke(address account) external onlyRole(KYC_OPERATOR_ROLE) {
        _verified[account] = false;
        emit Revoked(account);
    }

    function isVerified(address account) external view returns (bool) {
        return _verified[account];
    }
}
