// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Script.sol";
import "../contracts/StakeToken.sol";
import "../contracts/ValidatorRegistry.sol";
import "../contracts/StakingManager.sol";
import "../contracts/RewardDistribution.sol";

contract Deploy is Script {
    function run() external {
        uint256 deployerPk = vm.envUint("DEPLOYER_PK");
        address treasury   = vm.envOr("TREASURY",   msg.sender);
        address oracle     = vm.envOr("ORACLE",     msg.sender);

        vm.startBroadcast(deployerPk);

        // 1. Deploy token
        StakeToken token = new StakeToken();
        console.log("StakeToken       :", address(token));

        // 2. Deploy registry
        ValidatorRegistry reg = new ValidatorRegistry();
        console.log("ValidatorRegistry:", address(reg));

        // 3. Deploy staking manager
        StakingManager sm = new StakingManager(
            address(token),
            address(reg),
            oracle,
            payable(treasury)
        );
        console.log("StakingManager   :", address(sm));

        // 4. Transfer token ownership to StakingManager
        token.transferOwnership(address(sm));
        console.log("Token ownership  -> StakingManager");

        // 5. Deploy reward distributor
        RewardDistributor rd = new RewardDistributor(address(sm));
        console.log("RewardDistributor:", address(rd));

        vm.stopBroadcast();

        console.log("---");
        console.log("All contracts deployed successfully.");
    }
}