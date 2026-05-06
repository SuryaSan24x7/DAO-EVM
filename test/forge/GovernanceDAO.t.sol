// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../../contracts/GovernanceDAO.sol";
import "../../contracts/StakingManager.sol";
import "../../contracts/StakeToken.sol";
import "../../contracts/ValidatorRegistry.sol";

contract GovernanceDAOTest is Test {
    StakeToken token;
    ValidatorRegistry reg;
    StakingManager sm;
    GovernanceDAO dao;

    address validator = address(0xAB);
    address proposer = address(0x01);
    address voter1 = address(0x02);
    address voter2 = address(0x03);
    address oracle = address(0xCD);
    address payable treasury = payable(address(0xEF));

    function setUp() public {
    token = new StakeToken();
    reg = new ValidatorRegistry();
    sm = new StakingManager(address(token), address(reg), oracle, treasury);
    dao = new GovernanceDAO(address(sm), address(reg));

    token.transferOwnership(address(sm));

    vm.prank(validator);
    reg.register(bytes("pubkey"), 500);

    vm.prank(voter1);
    reg.register(bytes("pubkey2"), 500);

    vm.deal(validator, 50 ether);
    vm.prank(validator);
    sm.stake{value: 50 ether}(validator);

    vm.deal(voter1, 30 ether);
    vm.prank(voter1);
    sm.stake{value: 30 ether}(voter1);

    sm.transferOwnership(address(dao));
}

    function test_createProposal_success() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Increase min stake",
            address(0),
            2 ether
        );

        assertEq(dao.proposalCount(), 1);
        (uint256 id, address prop, , , , , , , , , , ) = dao.proposals(1);
        assertEq(id, 1);
        assertEq(prop, validator);
    }

    function test_createProposal_belowThreshold() public {
        vm.prank(proposer);
        reg.register(bytes("pubkey3"), 500);

        vm.deal(proposer, 1 ether);
        vm.prank(proposer);
        sm.stake{value: 1 ether}(proposer);

        vm.expectRevert("below proposal threshold");
        vm.prank(proposer);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );
    }

    function test_vote_success() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Increase min stake",
            address(0),
            2 ether
        );

        vm.prank(validator);
        dao.vote(1, true);

        (uint256 forVotes, uint256 againstVotes) = dao.getVotes(1);
        assertEq(forVotes, 50 ether);
        assertEq(againstVotes, 0);
    }

    function test_vote_doubleVote_reverts() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );

        vm.prank(validator);
        dao.vote(1, true);

        vm.expectRevert("already voted");
        vm.prank(validator);
        dao.vote(1, false);
    }

    function test_vote_multiVoter() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test proposal",
            address(0),
            0
        );

        vm.prank(validator);
        dao.vote(1, true);

        vm.prank(voter1);
        dao.vote(1, false);

        (uint256 forVotes, uint256 againstVotes) = dao.getVotes(1);
        assertEq(forVotes, 50 ether);
        assertEq(againstVotes, 30 ether);
    }

    function test_finalizeVoting_approved() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );

        vm.prank(validator);
        dao.vote(1, true);

        vm.warp(block.timestamp + 4 days);
        dao.finalizeVoting(1);

        (, , , GovernanceDAO.ProposalStatus status, , , , , , , , ) = dao.proposals(1);
        assertEq(uint256(status), uint256(GovernanceDAO.ProposalStatus.APPROVED));
    }

    function test_finalizeVoting_rejected() public {
        address voterHeavy = address(0x99);

        vm.prank(voterHeavy);
        reg.register(bytes("pubkey4"), 500);

        vm.deal(voterHeavy, 100 ether);
        vm.prank(voterHeavy);
        sm.stake{value: 100 ether}(voterHeavy);

        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );

        vm.prank(validator);
        dao.vote(1, true);

        vm.prank(voterHeavy);
        dao.vote(1, false);

        vm.warp(block.timestamp + 4 days);
        dao.finalizeVoting(1);

        (, , , GovernanceDAO.ProposalStatus status, , , , , , , , ) = dao.proposals(1);
        assertEq(uint256(status), uint256(GovernanceDAO.ProposalStatus.REJECTED));
    }

    function test_executeProposal_success() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.EMERGENCY_PAUSE,
            "Emergency pause",
            address(0),
            0
        );

        vm.prank(validator);
        dao.vote(1, true);

        vm.warp(block.timestamp + 4 days);
        dao.finalizeVoting(1);

        dao.executeProposal(1);

        (, , , GovernanceDAO.ProposalStatus status, , , , , , , , ) = dao.proposals(1);
        assertEq(uint256(status), uint256(GovernanceDAO.ProposalStatus.EXECUTED));
        assertTrue(sm.paused());
    }

    function test_setVotingPeriod() public {
        dao.setVotingPeriod(5 days);
        assertEq(dao.votingPeriod(), 5 days);
    }

    function test_setMinProposalThreshold() public {
        dao.setMinProposalThreshold(20 ether);
        assertEq(dao.minProposalThreshold(), 20 ether);
    }

    function test_vote_noVotingPower() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );

        vm.expectRevert("no voting power");
        vm.prank(proposer);
        dao.vote(1, true);
    }

    function test_vote_votingEnded() public {
        vm.prank(validator);
        dao.createProposal(
            GovernanceDAO.ProposalType.PARAMETER_CHANGE,
            "Test",
            address(0),
            0
        );

        vm.warp(block.timestamp + 4 days);

        vm.expectRevert("voting ended");
        vm.prank(validator);
        dao.vote(1, true);
    }
}