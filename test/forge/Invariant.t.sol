// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";

contract Handler is Test {
    StakingManager sm;
    address validator;
    address[] stakers;

    constructor(StakingManager _sm, address _v) {
        sm = _sm; validator = _v;
        for(uint i; i<3; i++) stakers.push(vm.addr(i + 100));
    }

    function stake(uint256 actorSeed, uint256 amt) public {
        amt = bound(amt, 1 ether, 100 ether);
        address actor = stakers[actorSeed % stakers.length];
        vm.deal(actor, amt);
        vm.prank(actor);
        sm.stake{value: amt}(validator);
    }
}

contract InvariantStaking is Test {
    StakingManager sm;
    Handler        handler;
    address        validator = address(0xAB);

    function setUp() public {
        StakeToken t = new StakeToken();
        ValidatorRegistry r = new ValidatorRegistry();
        sm = new StakingManager(address(t),address(r),address(0),payable(address(0)));
        t.transferOwnership(address(sm));
        vm.prank(validator); r.register(bytes("pk"),500);
        handler = new Handler(sm, validator);
        targetContract(address(handler));
    }

    function invariant_totalStakedIsSum() public view {
        assertEq(sm.totalStaked(), sm.stakedBalance(validator));
    }
}
