// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice Stablecoin que cobra 1 % en cada transferencia (fee-on-transfer).
contract FeeStablecoin is ERC20 {
    constructor() ERC20("Fee USD", "fUSD") {}

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function _update(address from, address to, uint256 value) internal override {
        if (from != address(0) && to != address(0)) {
            uint256 fee = value / 100;
            super._update(from, address(0xFEE), fee);
            value -= fee;
        }
        super._update(from, to, value);
    }
}

/// @notice Stablecoin con lista de bloqueo, como USDC o USDT.
contract BlacklistStablecoin is ERC20 {
    mapping(address => bool) public blocked;

    constructor() ERC20("Blacklist USD", "bUSD") {}

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function setBlocked(address account, bool value) external {
        blocked[account] = value;
    }

    function _update(address from, address to, uint256 value) internal override {
        require(!blocked[from] && !blocked[to], "blocked");
        super._update(from, to, value);
    }
}

/// @notice Stablecoin de 18 decimales, como DAI.
contract Stablecoin18 is ERC20 {
    constructor() ERC20("USD 18", "USD18") {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}
