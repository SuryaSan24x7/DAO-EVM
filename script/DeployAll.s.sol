// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Script.sol";

import "../contracts/StakeToken.sol";
import "../contracts/ValidatorRegistry.sol";
import "../contracts/StakingManager.sol";
import "../contracts/GovernanceDAO.sol";
import "../contracts/RewardDistribution.sol";
import "../contracts/CommissionSplitter.sol";
import "../contracts/SlashingAppeal.sol";
import "../contracts/ValidatorPerformance.sol";
import "../contracts/ValidatorUpgrade.sol";

contract DeployAll is Script {
    function run() external {
        uint256 deployerPk = vm.envUint("PRIVATE_KEY");

        address slashingOracle = vm.envAddress("SLASHING_ORACLE");
        address performanceOracle = vm.envAddress("PERFORMANCE_ORACLE");
        address appealCourt = vm.envAddress("APPEAL_COURT");
        address payable treasury = payable(vm.envAddress("TREASURY"));

        vm.startBroadcast(deployerPk);

        StakeToken token = new StakeToken();
        ValidatorRegistry registry = new ValidatorRegistry();

        StakingManager stakingManager = new StakingManager(
            address(token),
            address(registry),
            slashingOracle,
            treasury
        );

        GovernanceDAO dao = new GovernanceDAO(
            address(stakingManager),
            address(registry)
        );

        RewardDistributor rewardDistributor = new RewardDistributor(
            address(stakingManager)
        );

        CommissionSplitter commissionSplitter = new CommissionSplitter(
            address(stakingManager),
            address(registry)
        );

        SlashingAppeal slashingAppeal = new SlashingAppeal(
            address(stakingManager),
            address(registry)
        );

        ValidatorPerformance validatorPerformance = new ValidatorPerformance(
            address(registry),
            address(stakingManager),
            performanceOracle
        );

        ValidatorUpgrade validatorUpgrade = new ValidatorUpgrade(
            address(registry)
        );

        token.transferOwnership(address(stakingManager));
        stakingManager.transferOwnership(address(dao));

        slashingAppeal.setAppealCourt(appealCourt);

        console2.log("StakeToken:", address(token));
        console2.log("ValidatorRegistry:", address(registry));
        console2.log("StakingManager:", address(stakingManager));
        console2.log("GovernanceDAO:", address(dao));
        console2.log("RewardDistributor:", address(rewardDistributor));
        console2.log("CommissionSplitter:", address(commissionSplitter));
        console2.log("SlashingAppeal:", address(slashingAppeal));
        console2.log("ValidatorPerformance:", address(validatorPerformance));
        console2.log("ValidatorUpgrade:", address(validatorUpgrade));

        vm.stopBroadcast();
    }
}