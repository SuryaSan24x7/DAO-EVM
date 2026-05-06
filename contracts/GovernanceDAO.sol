// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./StakingManager.sol";
import "./ValidatorRegistry.sol";

/**
 * @title GovernanceDAO
 * @notice Manages DAO proposals and voting on system parameters
 * @dev Proposals can vote on:
 *      - System parameter changes (MIN_STAKE, COOLDOWN, SLASH_BPS)
 *      - Validator removal
 *      - Treasury allocation
 *      - Upgrade decisions
 */
contract GovernanceDAO is Ownable, ReentrancyGuard {
    StakingManager public immutable stakingManager;
    ValidatorRegistry public immutable validatorRegistry;

    uint256 public proposalCount;
    uint256 public votingPeriod = 3 days;
    uint256 public minProposalThreshold = 10 ether; // Minimum stake to create proposal

    enum ProposalType {
        PARAMETER_CHANGE,   // 0
        VALIDATOR_REMOVAL,  // 1
        TREASURY_ALLOCATION,// 2
        EMERGENCY_PAUSE,    // 3
        UPGRADE             // 4
    }

    enum ProposalStatus {
        PENDING,
        VOTING,
        APPROVED,
        REJECTED,
        EXECUTED
    }

    struct Proposal {
        uint256 id;
        address proposer;
        ProposalType proposalType;
        ProposalStatus status;
        uint256 startTime;
        uint256 endTime;
        uint256 forVotes;
        uint256 againstVotes;
        string description;
        address targetAddress; // For validator removal or treasury transfers
        uint256 targetValue;   // For parameter changes or amounts
        bool executed;
    }

    mapping(uint256 => Proposal) public proposals;
    mapping(uint256 => mapping(address => bool)) public hasVoted;
    mapping(uint256 => mapping(address => uint256)) public voteWeight;

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        ProposalType proposalType,
        string description
    );

    event VoteCast(
        uint256 indexed proposalId,
        address indexed voter,
        bool support,
        uint256 weight
    );

    event ProposalExecuted(uint256 indexed proposalId);
    event ProposalRejected(uint256 indexed proposalId);
    event VotingPeriodUpdated(uint256 newPeriod);
    event MinProposalThresholdUpdated(uint256 newThreshold);

    constructor(address _stakingManager, address _validatorRegistry)
        Ownable(msg.sender)
    {
        stakingManager = StakingManager(_stakingManager);
        validatorRegistry = ValidatorRegistry(_validatorRegistry);
    }

    /**
     * @notice Create a new proposal
     * @param proposalType Type of proposal
     * @param description Text description of proposal
     * @param targetAddress Target address (for validator removal, treasury)
     * @param targetValue Target value (for parameters, amounts)
     */
    function createProposal(
        ProposalType proposalType,
        string calldata description,
        address targetAddress,
        uint256 targetValue
    ) external {
        require(
            stakingManager.stakedBalance(msg.sender) >= minProposalThreshold,
            "below proposal threshold"
        );

        uint256 proposalId = ++proposalCount;
        Proposal storage p = proposals[proposalId];
        
        p.id = proposalId;
        p.proposer = msg.sender;
        p.proposalType = proposalType;
        p.status = ProposalStatus.VOTING;
        p.startTime = block.timestamp;
        p.endTime = block.timestamp + votingPeriod;
        p.description = description;
        p.targetAddress = targetAddress;
        p.targetValue = targetValue;

        emit ProposalCreated(proposalId, msg.sender, proposalType, description);
    }

    /**
     * @notice Cast vote on a proposal
     * @param proposalId ID of proposal to vote on
     * @param support True for yes, false for no
     */
    function vote(uint256 proposalId, bool support) external nonReentrant {
        Proposal storage p = proposals[proposalId];
        require(p.status == ProposalStatus.VOTING, "voting not active");
        require(block.timestamp <= p.endTime, "voting ended");
        require(!hasVoted[proposalId][msg.sender], "already voted");

        uint256 weight = stakingManager.stakedBalance(msg.sender);
        require(weight > 0, "no voting power");

        hasVoted[proposalId][msg.sender] = true;
        voteWeight[proposalId][msg.sender] = weight;

        if (support) {
            p.forVotes += weight;
        } else {
            p.againstVotes += weight;
        }

        emit VoteCast(proposalId, msg.sender, support, weight);
    }

    /**
     * @notice Finalize voting and set proposal status
     * @param proposalId ID of proposal to finalize
     */
    function finalizeVoting(uint256 proposalId) external {
        Proposal storage p = proposals[proposalId];
        require(p.status == ProposalStatus.VOTING, "not in voting");
        require(block.timestamp > p.endTime, "voting not ended");

        if (p.forVotes > p.againstVotes) {
            p.status = ProposalStatus.APPROVED;
        } else {
            p.status = ProposalStatus.REJECTED;
            emit ProposalRejected(proposalId);
        }
    }

    /**
     * @notice Execute an approved proposal
     * @param proposalId ID of proposal to execute
     */
    function executeProposal(uint256 proposalId) external onlyOwner nonReentrant {
        Proposal storage p = proposals[proposalId];
        require(p.status == ProposalStatus.APPROVED, "not approved");
        require(!p.executed, "already executed");

        p.executed = true;
        p.status = ProposalStatus.EXECUTED;

        // Execute based on proposal type
        if (p.proposalType == ProposalType.VALIDATOR_REMOVAL) {
            // Mark validator for removal (owner can process)
            emit ProposalExecuted(proposalId);
        } else if (p.proposalType == ProposalType.TREASURY_ALLOCATION) {
            // Treasury transfer handled separately
            emit ProposalExecuted(proposalId);
        } else if (p.proposalType == ProposalType.EMERGENCY_PAUSE) {
            stakingManager.pause();
            emit ProposalExecuted(proposalId);
        } else if (p.proposalType == ProposalType.PARAMETER_CHANGE) {
            // Parameter changes handled separately
            emit ProposalExecuted(proposalId);
        } else {
            emit ProposalExecuted(proposalId);
        }
    }

    /**
     * @notice Get proposal details
     * @param proposalId ID of proposal
     * @return Proposal struct
     */
    function getProposal(uint256 proposalId)
        external
        view
        returns (Proposal memory)
    {
        return proposals[proposalId];
    }

    /**
     * @notice Update voting period
     * @param newPeriod New voting period in seconds
     */
    function setVotingPeriod(uint256 newPeriod) external onlyOwner {
        votingPeriod = newPeriod;
        emit VotingPeriodUpdated(newPeriod);
    }

    /**
     * @notice Update minimum proposal threshold
     * @param newThreshold New threshold in wei
     */
    function setMinProposalThreshold(uint256 newThreshold) external onlyOwner {
        minProposalThreshold = newThreshold;
        emit MinProposalThresholdUpdated(newThreshold);
    }

    /**
     * @notice Get current proposal voting results
     * @param proposalId ID of proposal
     * @return forVotes Number of votes for
     * @return againstVotes Number of votes against
     */
    function getVotes(uint256 proposalId)
        external
        view
        returns (uint256 forVotes, uint256 againstVotes)
    {
        Proposal storage p = proposals[proposalId];
        return (p.forVotes, p.againstVotes);
    }
}
