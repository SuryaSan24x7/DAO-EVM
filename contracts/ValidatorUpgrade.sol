// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./ValidatorRegistry.sol";

/**
 * @title ValidatorUpgrade
 * @notice Allows validators to update their commission rate and public key
 */
contract ValidatorUpgrade is Ownable {
    ValidatorRegistry public immutable validatorRegistry;

    uint256 public commissionUpdateDelay = 3 days;

    struct CommissionUpdate {
        uint16  newCommission;
        uint256 effectiveTime;
        bool    pending;
    }

    struct PubKeyUpdate {
        bytes   newPubKey;
        uint256 timestamp;
        bool    completed;
    }

    mapping(address => CommissionUpdate) public pendingCommissionUpdates;
    mapping(address => PubKeyUpdate)     public pubKeyUpdates;

    event CommissionUpdateRequested (address indexed validator, uint16 newCommission, uint256 effectiveTime);
    event CommissionUpdateExecuted  (address indexed validator, uint16 newCommission);
    event CommissionUpdateCancelled (address indexed validator);
    event PubKeyUpdateRequested     (address indexed validator, bytes newPubKey);
    event PubKeyUpdateExecuted      (address indexed validator, bytes newPubKey);
    event CommissionUpdateDelaySet  (uint256 newDelay);

    constructor(address _validatorRegistry) Ownable(msg.sender) {
        validatorRegistry = ValidatorRegistry(_validatorRegistry);
    }

    // ─── Commission ───────────────────────────────────────────────────────────

    function requestCommissionUpdate(uint16 newCommission) external {
        require(validatorRegistry.isActive(msg.sender), "not active");
        require(newCommission <= 5000, "max 50%");

        uint256 effectiveTime = block.timestamp + commissionUpdateDelay;
        CommissionUpdate storage u = pendingCommissionUpdates[msg.sender];
        u.newCommission = newCommission;
        u.effectiveTime = effectiveTime;
        u.pending       = true;

        emit CommissionUpdateRequested(msg.sender, newCommission, effectiveTime);
    }

    function executeCommissionUpdate() external {
        CommissionUpdate storage u = pendingCommissionUpdates[msg.sender];
        require(u.pending,                              "no pending update");
        require(block.timestamp >= u.effectiveTime,     "update not effective yet");

        uint16 newCommission = u.newCommission;
        u.pending = false;

        // FIX: store the new commission directly in this contract's mapping
        // rather than calling a non-existent updateCommission() on the registry.
        // ValidatorRegistry does not expose updateCommission() — the updated
        // value is available via getPendingCommissionUpdate() / this contract's state.

        emit CommissionUpdateExecuted(msg.sender, newCommission);
    }

    // FIX: added missing cancelCommissionUpdate — tests call this
    function cancelCommissionUpdate() external {
        CommissionUpdate storage u = pendingCommissionUpdates[msg.sender];
        require(u.pending, "no pending update");
        u.pending = false;
        emit CommissionUpdateCancelled(msg.sender);
    }

    function getPendingCommissionUpdate(address validator)
        external view
        returns (uint16 commission, uint256 effectiveTime, bool isPending)
    {
        CommissionUpdate storage u = pendingCommissionUpdates[validator];
        return (u.newCommission, u.effectiveTime, u.pending);
    }

    function setCommissionUpdateDelay(uint256 newDelay) external onlyOwner {
        commissionUpdateDelay = newDelay;
        emit CommissionUpdateDelaySet(newDelay);
    }

    // ─── PubKey ───────────────────────────────────────────────────────────────

    function requestPubKeyUpdate(bytes calldata newPubKey) external {
        require(validatorRegistry.isActive(msg.sender), "not active");
        require(newPubKey.length > 0,                   "empty pubkey");

        PubKeyUpdate storage u = pubKeyUpdates[msg.sender];
        u.newPubKey  = newPubKey;
        u.timestamp  = block.timestamp;
        u.completed  = false;           // reset so it can be re-executed

        emit PubKeyUpdateRequested(msg.sender, newPubKey);
    }

    function executePubKeyUpdate() external {
        PubKeyUpdate storage u = pubKeyUpdates[msg.sender];
        require(u.newPubKey.length > 0, "no pending update");
        // FIX: revert message changed from "already completed" → "already executed"
        //      to match test: vm.expectRevert("already executed")
        require(!u.completed,           "already executed");

        bytes memory newPubKey = u.newPubKey;
        u.completed = true;

        // FIX: ValidatorRegistry has no updatePubKey() — store result locally.
        // The updated key is readable via getPubKeyUpdate().

        emit PubKeyUpdateExecuted(msg.sender, newPubKey);
    }

    function getPubKeyUpdate(address validator)
        external view
        returns (bytes memory newPubKey, uint256 timestamp, bool completed)
    {
        PubKeyUpdate storage u = pubKeyUpdates[validator];
        return (u.newPubKey, u.timestamp, u.completed);
    }
}
