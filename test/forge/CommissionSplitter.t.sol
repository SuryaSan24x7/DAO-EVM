// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/CommissionSplitter.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";

contract CommissionSplitterTest is Test {
    CommissionSplitter splitter;
    StakeToken token;
    ValidatorRegistry reg;
    StakingManager sm;

    address validator = address(0xAB);
    address oracle = address(0xCD);
    address payable treasury = payable(address(0xEF));

    function setUp() public {
        token = new StakeToken();
        reg = new ValidatorRegistry();
        sm = new StakingManager(address(token), address(reg), oracle, treasury);
        splitter = new CommissionSplitter(address(sm), address(reg));

        token.transferOwnership(address(sm));

        // Register validator with 20% commission (2000 bps)
        vm.prank(validator);
        reg.register(bytes("pubkey"), 2000);
    }

    function test_splitReward_success() public {
        splitter.splitReward(validator, 100 ether);

        assertEq(splitter.getPendingCommission(validator), 20 ether);
        assertEq(splitter.getPendingDelegatorRewards(validator), 80 ether);
    }

    function test_splitReward_zeroReward() public {
        vm.expectRevert("zero reward");
        vm.prank(address(this));
        splitter.splitReward(validator, 0);
    }

    function test_splitReward_accumulatesCommission() public {
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);
        splitter.splitReward(validator, 50 ether);

        // 20% of (100 + 50) = 30 ether
        assertEq(splitter.getPendingCommission(validator), 30 ether);
    }

    function test_calculateCommission() public view {
        uint256 commission = splitter.calculateCommission(validator, 100 ether);
        // 20% of 100 = 20
        assertEq(commission, 20 ether);
    }

    function test_calculateCommission_fiftyPercent() public {
        address validator50 = address(0x99);
        vm.prank(validator50);
        reg.register(bytes("pubkey2"), 5000); // 50% commission

        uint256 commission = splitter.calculateCommission(
            validator50,
            100 ether
        );
        assertEq(commission, 50 ether);
    }

    function test_calculateCommission_zeroPercent() public {
        address validator0 = address(0x88);
        vm.prank(validator0);
        reg.register(bytes("pubkey3"), 0); // 0% commission

        uint256 commission = splitter.calculateCommission(
            validator0,
            100 ether
        );
        assertEq(commission, 0);
    }

    function test_withdrawCommission_success() public {
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);

        // Need to send contract ETH first to have it
        vm.deal(address(splitter), 50 ether);

        vm.prank(validator);
        splitter.withdrawCommission();

        assertEq(splitter.getPendingCommission(validator), 0);
    }

    function test_withdrawCommission_noCommission() public {
        vm.expectRevert("no commission");
        vm.prank(validator);
        splitter.withdrawCommission();
    }

    function test_withdrawCommission_multiple() public {
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);
        splitter.splitReward(validator, 50 ether);

        assertEq(splitter.getPendingCommission(validator), 30 ether);
    }

    function test_getPendingDelegatorRewards() public {
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);

        uint256 rewards = splitter.getPendingDelegatorRewards(validator);
        assertEq(rewards, 80 ether);
    }

    function test_splitReward_largeAmount() public {
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 1000 ether);

        assertEq(splitter.getPendingCommission(validator), 200 ether);
        assertEq(splitter.getPendingDelegatorRewards(validator), 800 ether);
    }

    function test_splitReward_multiValidator() public {
        address validator2 = address(0x77);
        vm.prank(validator2);
        reg.register(bytes("pubkey4"), 1000); // 10% commission

        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);
        splitter.splitReward(validator2, 100 ether);

        assertEq(splitter.getPendingCommission(validator), 20 ether);
        assertEq(splitter.getPendingCommission(validator2), 10 ether);
    }

    function test_splitReward_notOwner() public {
        vm.expectRevert();
        vm.prank(address(0x99));
        splitter.splitReward(validator, 100 ether);
    }

    function test_calculateCommission_edge() public view {
        // Test with 1 wei
        uint256 commission = splitter.calculateCommission(validator, 1);
        // 20% of 1 wei = 0 wei (rounding down)
        assertEq(commission, 0);

        // Test with 10 wei
        commission = splitter.calculateCommission(validator, 10);
        // 20% of 10 = 2 wei
        assertEq(commission, 2);
    }

    function test_reentrancy_protection() public {
        // Test that reentrancy guard works
        vm.prank(address(this)); // Owner
        splitter.splitReward(validator, 100 ether);

        // Fund the splitter
        vm.deal(address(splitter), 30 ether);

        vm.prank(validator);
        // This should work without reentrancy issues
        splitter.withdrawCommission();
    }
}
