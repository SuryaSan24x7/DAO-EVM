// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract StakeToken is ERC20, Ownable {
    constructor() ERC20("StakeToken", "STK") Ownable(msg.sender) {}

    function mint(address to, uint256 amt) external onlyOwner {
        _mint(to, amt);
    }
    function burn(address from, uint256 amt) external onlyOwner {
        _burn(from, amt);
    }
}