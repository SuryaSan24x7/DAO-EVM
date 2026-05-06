// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/RewardDistribution.sol";

contract RDTest is Test {
    StakeToken token;
    ValidatorRegistry reg;
    StakingManager sm;
    RewardDistributor rd;

    address validator = address(0xAB);
    address staker = address(0xCD);
    address owner;

    function setUp() public {
        owner = address(this);
        token = new StakeToken();
        reg = new ValidatorRegistry();
        sm = new StakingManager(
            address(token),
            address(reg),
            address(0xEE),
            payable(address(0xFF))
        );
        rd = new RewardDistributor(address(sm));
        token.transferOwnership(address(sm));

        vm.prank(validator);
        reg.register(bytes("pk"), 500);

        vm.deal(staker, 10 ether);
        vm.prank(staker);
        sm.stake{value: 5 ether}(validator);
    }

    function test_advanceEpoch_tooEarly_reverts() public {
        vm.expectRevert("too early");
        rd.advanceEpoch{value: 1 ether}();
    }

    function test_advanceEpoch_works() public {
        vm.warp(block.timestamp + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();
        assertEq(rd.epoch(), 1);
        assertEq(rd.epochRewards(1), 1 ether);
    }

    function test_claim_receivesReward() public {
        vm.warp(block.timestamp + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();

        uint256 before = staker.balance;
        vm.prank(staker);
        rd.claim(validator);
        assertGt(staker.balance, before);
    }

    function test_claim_nothingToClaim_reverts() public {
        vm.expectRevert("nothing to claim");
        vm.prank(staker);
        rd.claim(validator);
    }

    function test_multiEpoch_accumulates() public {
        for (uint i; i < 3; i++) {
            vm.warp(rd.lastEpochTime() + 1 days + 1);
            rd.advanceEpoch{value: 1 ether}();
        }

        assertEq(rd.epoch(), 3);

        uint256 before = staker.balance;
        vm.prank(staker);
        rd.claim(validator);
        assertApproxEqAbs(staker.balance - before, 3 ether, 0.01 ether);
    }

    function test_zeroTotalStaked_epoch_skipped() public {
        vm.prank(staker);
        sm.unstake(5 ether);

        vm.warp(rd.lastEpochTime() + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();

        vm.warp(rd.lastEpochTime() + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();

        vm.prank(staker);
        rd.claim(validator);
    }

    // KEPT: uses staker (lastClaimed=0) against validator2 (stakedBalance=0)
    // hits the if(total > 0) FALSE branch — no ETH transferred
    function test_claim_zeroReward_noTransfer() public {
        address validator2 = address(0x22);
        vm.prank(validator2);
        reg.register(bytes("pk2"), 500);

        vm.warp(block.timestamp + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();

        uint256 before = address(staker).balance;
        vm.prank(staker);
        rd.claim(validator2);

        assertEq(address(staker).balance, before);
    }
    function test_zeroTotalStaked_continue_branch() public {
        // epoch 1: zero totalStaked (unstake first)
        vm.prank(staker);
        sm.unstake(5 ether);
        assertEq(sm.totalStaked(), 0);

        vm.warp(block.timestamp + 1 days + 1);
        rd.advanceEpoch{value: 1 ether}();
        assertEq(rd.epochTotalStaked(1), 0); // confirm continue branch will fire

        // use a fresh address that hasn't claimed yet
        address claimer = address(0x55);
        vm.prank(claimer);
        rd.claim(validator); // epoch 1 skipped via continue, total=0, no transfer
    }
    receive() external payable {}
}
