// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/SlashingAppeal.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";

contract SlashingAppealTest is Test {
    SlashingAppeal appeal;
    StakeToken token;
    ValidatorRegistry reg;
    StakingManager sm;

    address validator = address(0xAB);
    address oracle = address(0xCD);
    address payable treasury = payable(address(0xEF));
    address court = address(0x55);

    function setUp() public {
        token = new StakeToken();
        reg = new ValidatorRegistry();
        sm = new StakingManager(address(token), address(reg), oracle, treasury);
        appeal = new SlashingAppeal(address(sm), address(reg));

        token.transferOwnership(address(sm));

        // Register validator
        vm.prank(validator);
        reg.register(bytes("pubkey"), 500);

        // Set appeal court
        appeal.setAppealCourt(court);
    }

    function test_submitAppeal_success() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Slashing was unfair", 5 ether);

        assertEq(appeal.appealCount(), 1);
        SlashingAppeal.Appeal memory a = appeal.getAppeal(1);
        assertEq(a.validator, validator);
        assertEq(a.slashAmount, 5 ether);
    }

    function test_submitAppeal_wrongBond() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        vm.expectRevert("incorrect bond amount");
        appeal.submitAppeal{value: 0.5 ether}("Test", 5 ether);
    }

    function test_submitAppeal_notActive() public {
        address inactiveAddr = address(0x99);
        vm.deal(inactiveAddr, 2 ether);
        vm.prank(inactiveAddr);
        vm.expectRevert("not active validator");
        appeal.submitAppeal{value: 1 ether}("Test", 5 ether);
    }

    function test_submitAppeal_emptyReason() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        vm.expectRevert("reason required");
        appeal.submitAppeal{value: 1 ether}("", 5 ether);
    }

    function test_approveAppeal() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test appeal", 5 ether);

        vm.prank(court);
        appeal.approveAppeal(1, 2.5 ether);

        SlashingAppeal.Appeal memory a = appeal.getAppeal(1);
        assertEq(uint256(a.status), uint256(SlashingAppeal.AppealStatus.APPROVED));
        assertTrue(a.bondReturned);
    }

    function test_rejectAppeal() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test appeal", 5 ether);

        vm.prank(court);
        appeal.rejectAppeal(1);

        SlashingAppeal.Appeal memory a = appeal.getAppeal(1);
        assertEq(uint256(a.status), uint256(SlashingAppeal.AppealStatus.REJECTED));
    }

    function test_withdrawBond_afterApproval() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test", 5 ether);

        vm.prank(court);
        appeal.approveAppeal(1, 0);

        uint256 balanceBefore = validator.balance;
        vm.prank(validator);
        appeal.withdrawBond();

        uint256 balanceAfter = validator.balance;
        assertEq(balanceAfter - balanceBefore, 1 ether);
    }

    function test_withdrawBond_nothingPending() public {
        vm.expectRevert("no pending bond");
        vm.prank(validator);
        appeal.withdrawBond();
    }

    function test_approveAppeal_refund() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test", 10 ether);

        vm.prank(court);
        appeal.approveAppeal(1, 3 ether);

        SlashingAppeal.Appeal memory a = appeal.getAppeal(1);
        assertEq(a.slashAmount, 10 ether);
    }

    function test_approveAppeal_excessRefund() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test", 5 ether);

        vm.prank(court);
        vm.expectRevert("excess refund");
        appeal.approveAppeal(1, 10 ether);
    }

    function test_setAppealCourt() public {
        address newCourt = address(0x77);
        appeal.setAppealCourt(newCourt);
        assertEq(appeal.appealCourt(), newCourt);
    }

    function test_setAppealBond() public {
        appeal.setAppealBond(2 ether);
        assertEq(appeal.appealBond(), 2 ether);
    }

    function test_approveAppeal_notCourt() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test", 5 ether);

        vm.expectRevert("not appeal court");
        vm.prank(address(0x99));
        appeal.approveAppeal(1, 0);
    }

    function test_rejectAppeal_notCourt() public {
        vm.deal(validator, 2 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Test", 5 ether);

        vm.expectRevert("not appeal court");
        vm.prank(address(0x99));
        appeal.rejectAppeal(1);
    }

    function test_getPendingAppealCount() public {
        // Create multiple appeals
        vm.deal(validator, 5 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Appeal 1", 5 ether);

        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Appeal 2", 5 ether);

        // Register second validator
        address validator2 = address(0xAA);
        vm.prank(validator2);
        reg.register(bytes("pubkey2"), 500);

        // Appeal from validator2
        vm.deal(validator2, 2 ether);
        vm.prank(validator2);
        appeal.submitAppeal{value: 1 ether}("Appeal 3", 5 ether);

        uint256 count = appeal.getPendingAppealCount(validator);
        assertEq(count, 2);
    }

    function test_multipleAppeals_workflow() public {
        // First appeal approved
        vm.deal(validator, 5 ether);
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Appeal 1", 5 ether);

        vm.prank(court);
        appeal.approveAppeal(1, 2 ether);

        // Second appeal rejected
        vm.prank(validator);
        appeal.submitAppeal{value: 1 ether}("Appeal 2", 5 ether);

        vm.prank(court);
        appeal.rejectAppeal(2);

        SlashingAppeal.Appeal memory a1 = appeal.getAppeal(1);
        SlashingAppeal.Appeal memory a2 = appeal.getAppeal(2);

        assertEq(uint256(a1.status), uint256(SlashingAppeal.AppealStatus.APPROVED));
        assertEq(uint256(a2.status), uint256(SlashingAppeal.AppealStatus.REJECTED));
    }
}
