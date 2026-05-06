// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/ValidatorRegistry.sol";

contract RegTest is Test {
    ValidatorRegistry reg;
    address op = address(0x01);

    function setUp() public {
        reg = new ValidatorRegistry();
        vm.prank(op);
        reg.register(bytes("pubkey"), 500);
    }

    function test_doubleRegister_reverts() public {
        vm.expectRevert("already registered");
        vm.prank(op);
        reg.register(bytes("pubkey"), 500);
    }

    function test_commissionCap_reverts() public {
        vm.expectRevert("max 50%");
        vm.prank(address(0x02));
        reg.register(bytes("pk"), 5001);
    }

    function test_isActive_true() public view {
        assertTrue(reg.isActive(op));
    }

    function test_initiateExit_setsTime() public {
        vm.prank(op);
        reg.initiateExit();
        (,,,, uint256 exitTime) = reg.validators(op);
        assertEq(exitTime, block.timestamp + 7 days);
    }

    function test_finalizeExit_tooEarly_reverts() public {
        vm.prank(op);
        reg.initiateExit();
        vm.expectRevert("too early");
        vm.prank(op);
        reg.finalizeExit();
    }

    function test_finalizeExit_deactivates() public {
        vm.prank(op);
        reg.initiateExit();
        vm.warp(block.timestamp + 7 days + 1);
        vm.prank(op);
        reg.finalizeExit();
        assertFalse(reg.isActive(op));
    }

    function test_initiateExit_notActive_reverts() public {
        vm.prank(op);
        reg.initiateExit();
        vm.warp(block.timestamp + 7 days + 1);
        vm.prank(op);
        reg.finalizeExit();
        vm.expectRevert("not active");
        vm.prank(op);
        reg.initiateExit();
    }
}