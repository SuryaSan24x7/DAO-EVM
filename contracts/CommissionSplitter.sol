// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./StakingManager.sol";
import "./ValidatorRegistry.sol";

/**
 * @title CommissionSplitter
 * @notice Automatically splits rewards between validators and delegators
 * @dev Based on validator commission percentage
 */
contract CommissionSplitter is Ownable, ReentrancyGuard {
    StakingManager public immutable stakingManager;
    ValidatorRegistry public immutable validatorRegistry;

    mapping(address => uint256) public validatorCommissions; // Pending commissions
    mapping(address => uint256) public delegatorRewards;     // Pending delegator rewards

    event CommissionSplit(
        address indexed validator,
        uint256 totalReward,
        uint256 validatorShare,
        uint256 delegatorShare
    );

    event CommissionWithdrawn(address indexed validator, uint256 amount);
    event RewardWithdrawn(address indexed delegator, uint256 amount);

    constructor(address _stakingManager, address _validatorRegistry)
        Ownable(msg.sender)
    {
        stakingManager = StakingManager(_stakingManager);
        validatorRegistry = ValidatorRegistry(_validatorRegistry);
    }

    /**
     * @notice Split a reward between validator and delegators
     * @dev Should be called by RewardDistributor when distributing rewards
     * @param validator Validator address
     * @param totalReward Total reward to split
     */
    function splitReward(address validator, uint256 totalReward)
        external
        onlyOwner
        nonReentrant
    {
        require(totalReward > 0, "zero reward");

        // Get validator's commission
        (, , uint16 commissionBps, , ) = validatorRegistry.validators(
            validator
        );

        // Calculate shares
        uint256 validatorShare = (totalReward * commissionBps) / 10_000;
        uint256 delegatorShare = totalReward - validatorShare;

        // Store shares for withdrawal
        validatorCommissions[validator] += validatorShare;
        delegatorRewards[validator] += delegatorShare;

        emit CommissionSplit(
            validator,
            totalReward,
            validatorShare,
            delegatorShare
        );
    }

    /**
     * @notice Withdraw accumulated commission
     * @dev Only validator can withdraw their own commission
     */
    function withdrawCommission() external nonReentrant {
        uint256 amount = validatorCommissions[msg.sender];
        require(amount > 0, "no commission");

        validatorCommissions[msg.sender] = 0;
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "transfer failed");

        emit CommissionWithdrawn(msg.sender, amount);
    }

    /**
     * @notice Get pending commission for validator
     * @param validator Validator address
     * @return commission Pending commission amount
     */
    function getPendingCommission(address validator)
        external
        view
        returns (uint256)
    {
        return validatorCommissions[validator];
    }

    /**
     * @notice Get pending delegator rewards for a validator
     * @param validator Validator address
     * @return rewards Pending delegator rewards
     */
    function getPendingDelegatorRewards(address validator)
        external
        view
        returns (uint256)
    {
        return delegatorRewards[validator];
    }

    /**
     * @notice Calculate commission for a reward amount
     * @param validator Validator address
     * @param rewardAmount Reward to calculate from
     * @return commission Commission amount
     */
    function calculateCommission(address validator, uint256 rewardAmount)
        external
        view
        returns (uint256)
    {
        (, , uint16 commissionBps, , ) = validatorRegistry.validators(
            validator
        );
        return (rewardAmount * commissionBps) / 10_000;
    }
}
