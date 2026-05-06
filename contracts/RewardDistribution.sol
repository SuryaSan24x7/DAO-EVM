// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "./StakingManager.sol";

contract RewardDistributor is Ownable, Pausable {
    StakingManager public immutable sm;

    uint256 public epoch;
    uint256 public epochDuration = 1 days;
    uint256 public lastEpochTime;

    mapping(uint256 => uint256) public epochRewards;
    mapping(uint256 => uint256) public epochTotalStaked;
    mapping(address => uint256) public lastClaimed;

    event EpochAdvanced(uint256 epoch, uint256 reward);
    event Claimed(address indexed who, uint256 amt);

    constructor(address _sm) Ownable(msg.sender) {
        sm            = StakingManager(_sm);
        lastEpochTime = block.timestamp;
    }

    function pause()   external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    function advanceEpoch() external payable onlyOwner whenNotPaused {
        require(
            block.timestamp >= lastEpochTime + epochDuration,
            "too early"
        );
        epoch++;
        epochRewards[epoch]     = msg.value;
        epochTotalStaked[epoch] = sm.totalStaked();
        lastEpochTime           = block.timestamp;
        emit EpochAdvanced(epoch, msg.value);
    }

    function claim(address validator) external whenNotPaused {
        uint256 from = lastClaimed[msg.sender] + 1;
        require(from <= epoch, "nothing to claim");
        uint256 total;
        for (uint256 e = from; e <= epoch; e++) {
            if (epochTotalStaked[e] == 0) continue;
            // FIX: was sm.stakedBalance(msg.sender) — always 0 since stake is
            // recorded per validator address, not per claimer address
            uint256 vStake = sm.stakedBalance(validator);
            total += epochRewards[e] * vStake / epochTotalStaked[e];
        }
        lastClaimed[msg.sender] = epoch;
        if (total > 0) {
            (bool success, ) = payable(msg.sender).call{value: total}("");
            require(success);
            emit Claimed(msg.sender, total);
        }
    }

    receive() external payable {}
}
