// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";

contract StakingTest is Test {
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
        token.transferOwnership(address(sm));

        // register validator
        vm.prank(validator);
        reg.register(bytes("pubkey"), 500);
    }

    function test_stake_mintsToken() public {
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        assertEq(token.balanceOf(address(this)), 2 ether);
        assertEq(sm.totalStaked(), 2 ether);
    }

    function test_stake_belowMin_reverts() public {
        vm.deal(address(this), 0.5 ether);
        vm.expectRevert("below minimum");
        sm.stake{value: 0.5 ether}(validator);
    }

    function test_unstake_cooldown() public {
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        sm.unstake(2 ether);
        vm.expectRevert("cooldown active");
        sm.withdraw();
        vm.warp(block.timestamp + 2 days + 1);
        sm.withdraw();
        assertEq(address(this).balance, 2 ether);
    }

    function test_slash_deducts() public {
        vm.deal(address(this), 10 ether);
        sm.stake{value: 10 ether}(validator);
        vm.prank(oracle);
        sm.slash(validator);
        assertEq(sm.stakedBalance(validator), 9.5 ether);
    }
    function test_pause_blocksStake() public {
        sm.pause();
        vm.deal(address(this), 2 ether);
        vm.expectRevert();
        sm.stake{value: 2 ether}(validator);
    }

    function test_unpause_allowsStake() public {
        sm.pause();
        sm.unpause();
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        assertEq(sm.stakedBalance(validator), 2 ether);
    }

    function test_pause_notOwner_reverts() public {
        vm.prank(address(0x99));
        vm.expectRevert();
        sm.pause();
    }
    function testFuzz_stake(uint256 amt) public {
        amt = bound(amt, 1 ether, 1000 ether);
        vm.deal(address(this), amt);
        sm.stake{value: amt}(validator);
        assertEq(sm.stakedBalance(validator), amt);
    }
    function test_withdraw_nothingPending_reverts() public {
        vm.expectRevert("nothing to withdraw");
        sm.withdraw();
    }

    function test_unstake_zero_reverts() public {
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        vm.expectRevert("zero amount");
        sm.unstake(0);
    }

    function test_slash_notOracle_reverts() public {
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        vm.prank(address(0x99));
        vm.expectRevert("not oracle");
        sm.slash(validator);
    }

    function test_pause_blocksUnstake() public {
        vm.deal(address(this), 2 ether);
        sm.stake{value: 2 ether}(validator);
        sm.pause();
        vm.expectRevert();
        sm.unstake(2 ether);
    }

    function test_stake_inactiveValidator_reverts() public {
        // validator initiates exit
        vm.prank(validator);
        reg.initiateExit();
        vm.warp(block.timestamp + 7 days + 1);
        vm.prank(validator);
        reg.finalizeExit();

        // staking against inactive validator should revert
        vm.deal(address(this), 2 ether);
        vm.expectRevert("validator not active");
        sm.stake{value: 2 ether}(validator);
    }

    receive() external payable {}
}
