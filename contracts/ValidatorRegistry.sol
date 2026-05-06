// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";

contract ValidatorRegistry is Ownable {
    struct Validator {
        address operator;
        bytes   pubkey;
        uint16  commissionBps;
        bool    active;
        uint256 exitTime;
    }

    uint256 public constant UNBONDING = 7 days;
    mapping(address => Validator) public validators;

    event Registered(address indexed operator);
    event ExitInitiated(address indexed operator, uint256 exitTime);
    event Deregistered(address indexed operator);

    constructor() Ownable(msg.sender) {}

    function register(bytes calldata pubkey, uint16 commission) external {
        require(!validators[msg.sender].active, "already registered");
        require(commission <= 5000, "max 50%");
        validators[msg.sender] = Validator(
            msg.sender, pubkey, commission, true, 0
        );
        emit Registered(msg.sender);
    }

    function initiateExit() external {
        require(validators[msg.sender].active, "not active");
        validators[msg.sender].exitTime = block.timestamp + UNBONDING;
        emit ExitInitiated(msg.sender, block.timestamp + UNBONDING);
    }

    function finalizeExit() external {
        Validator storage v = validators[msg.sender];
        require(v.exitTime > 0 && block.timestamp >= v.exitTime, "too early");
        v.active = false;
        emit Deregistered(msg.sender);
    }

    function isActive(address op) external view returns (bool) {
        return validators[op].active;
    }

    function updateCommission(uint16 newCommission) external {
        require(validators[msg.sender].active, "not active");
        require(newCommission <= 5000, "max 50%");
        validators[msg.sender].commissionBps = newCommission;
    }

    function updatePubKey(bytes calldata newPubKey) external {
        require(validators[msg.sender].active, "not active");
        require(newPubKey.length > 0, "empty pubkey");
        validators[msg.sender].pubkey = newPubKey;
    }
}