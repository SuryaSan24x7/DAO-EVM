// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/ValidatorUpgrade.sol";
import "../../contracts/ValidatorRegistry.sol";

contract ValidatorUpgradeTest is Test {
    ValidatorUpgrade upgrader;
    ValidatorRegistry reg;

    address validator = address(0xAB);

    function setUp() public {
        reg = new ValidatorRegistry();
        upgrader = new ValidatorUpgrade(address(reg));

        // Register validator with 15% commission
        vm.prank(validator);
        reg.register(bytes("pubkey"), 1500);
    }

    function test_requestCommissionUpdate_success() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000); // Change to 20%

        (uint16 newCommission, uint256 effectiveTime, bool pending) = upgrader
            .getPendingCommissionUpdate(validator);

        assertEq(newCommission, 2000);
        assertEq(effectiveTime, block.timestamp + 3 days);
        assertTrue(pending);
    }

    function test_requestCommissionUpdate_maxCommission() public {
        vm.prank(validator);
        vm.expectRevert("max 50%");
        upgrader.requestCommissionUpdate(5001);
    }

    function test_requestCommissionUpdate_notActive() public {
        address inactiveValidator = address(0x99);
        vm.expectRevert("not active");
        vm.prank(inactiveValidator);
        upgrader.requestCommissionUpdate(2000);
    }

    function test_executeCommissionUpdate_tooEarly() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000);

        vm.expectRevert("update not effective yet");
        vm.prank(validator);
        upgrader.executeCommissionUpdate();
    }

    function test_executeCommissionUpdate_success() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000);

        vm.warp(block.timestamp + 3 days + 1);

        vm.prank(validator);
        upgrader.executeCommissionUpdate();

        (uint16 newCommission, , bool pending) = upgrader
            .getPendingCommissionUpdate(validator);

        assertEq(newCommission, 2000);
        assertFalse(pending);
    }

    function test_executeCommissionUpdate_noPending() public {
        vm.expectRevert("no pending update");
        vm.prank(validator);
        upgrader.executeCommissionUpdate();
    }

    function test_cancelCommissionUpdate() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000);

        vm.prank(validator);
        upgrader.cancelCommissionUpdate();

        (, , bool pending) = upgrader.getPendingCommissionUpdate(validator);
        assertFalse(pending);
    }

    function test_cancelCommissionUpdate_noPending() public {
        vm.expectRevert("no pending update");
        vm.prank(validator);
        upgrader.cancelCommissionUpdate();
    }

    function test_requestPubKeyUpdate() public {
        bytes memory newPubKey = bytes("new_pubkey_data");

        vm.prank(validator);
        upgrader.requestPubKeyUpdate(newPubKey);

        (bytes memory key, uint256 timestamp, bool completed) = upgrader
            .getPubKeyUpdate(validator);

        assertEq(key, newPubKey);
        assertEq(timestamp, block.timestamp);
        assertFalse(completed);
    }

    function test_requestPubKeyUpdate_emptyKey() public {
        vm.expectRevert("empty pubkey");
        vm.prank(validator);
        upgrader.requestPubKeyUpdate(bytes(""));
    }

    function test_requestPubKeyUpdate_notActive() public {
        address inactiveValidator = address(0x99);
        vm.expectRevert("not active");
        vm.prank(inactiveValidator);
        upgrader.requestPubKeyUpdate(bytes("key"));
    }

    function test_executePubKeyUpdate() public {
        bytes memory newPubKey = bytes("new_pubkey");

        vm.prank(validator);
        upgrader.requestPubKeyUpdate(newPubKey);

        vm.prank(validator);
        upgrader.executePubKeyUpdate();

        (, , bool completed) = upgrader.getPubKeyUpdate(validator);
        assertTrue(completed);
    }

    function test_executePubKeyUpdate_noPending() public {
        vm.expectRevert("no pending update");
        vm.prank(validator);
        upgrader.executePubKeyUpdate();
    }

    function test_executePubKeyUpdate_alreadyExecuted() public {
        bytes memory newPubKey = bytes("new_pubkey");

        vm.prank(validator);
        upgrader.requestPubKeyUpdate(newPubKey);

        vm.prank(validator);
        upgrader.executePubKeyUpdate();

        vm.expectRevert("already executed");
        vm.prank(validator);
        upgrader.executePubKeyUpdate();
    }

    function test_setCommissionUpdateDelay() public {
        upgrader.setCommissionUpdateDelay(7 days);
        assertEq(upgrader.commissionUpdateDelay(), 7 days);
    }

    function test_multipleCommissionUpdates() public {
        // First update
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000);

        vm.warp(block.timestamp + 3 days + 1);

        vm.prank(validator);
        upgrader.executeCommissionUpdate();

        // Second update
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2500);

        (uint16 newCommission, , bool pending) = upgrader
            .getPendingCommissionUpdate(validator);

        assertEq(newCommission, 2500);
        assertTrue(pending);
    }

    function test_requestPubKeyUpdate_multiple() public {
        bytes memory key1 = bytes("pubkey1");
        bytes memory key2 = bytes("pubkey2");

        vm.prank(validator);
        upgrader.requestPubKeyUpdate(key1);

        vm.prank(validator);
        upgrader.requestPubKeyUpdate(key2);

        (bytes memory key, , ) = upgrader.getPubKeyUpdate(validator);
        assertEq(key, key2); // Latest update
    }

    function test_commissionUpdate_zero() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(0);

        vm.warp(block.timestamp + 3 days + 1);

        vm.prank(validator);
        upgrader.executeCommissionUpdate();

        (uint16 newCommission, , bool pending) = upgrader
            .getPendingCommissionUpdate(validator);

        assertEq(newCommission, 0);
        assertFalse(pending);
    }

    function test_commissionUpdate_maxValue() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(5000); // Max 50%

        vm.warp(block.timestamp + 3 days + 1);

        vm.prank(validator);
        upgrader.executeCommissionUpdate();

        (uint16 newCommission, , ) = upgrader.getPendingCommissionUpdate(
            validator
        );

        assertEq(newCommission, 5000);
    }

    function test_onlyOwner_setDelay() public {
        vm.expectRevert();
        vm.prank(address(0x99));
        upgrader.setCommissionUpdateDelay(7 days);
    }

    function test_delayConfiguration() public {
        vm.prank(validator);
        upgrader.requestCommissionUpdate(2000);

        upgrader.setCommissionUpdateDelay(1 days);

        // Old request still takes 3 days
        (uint16 newCommission, uint256 effectiveTime, ) = upgrader
            .getPendingCommissionUpdate(validator);

        // Warp to old time
        vm.warp(effectiveTime);

        vm.prank(validator);
        upgrader.executeCommissionUpdate();

        assertEq(newCommission, 2000);
    }
}
