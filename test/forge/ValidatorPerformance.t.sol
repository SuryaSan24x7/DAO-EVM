// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "../../contracts/ValidatorRegistry.sol";
import "../../contracts/StakingManager.sol";

/**
 * @title ValidatorPerformance
 * @notice Tracks validator uptime, slashing history, and reputation
 */
contract ValidatorPerformance is Ownable {
    ValidatorRegistry public immutable validatorRegistry;
    StakingManager    public immutable stakingManager;

    address public performanceOracle;

    struct PerformanceMetrics {
        address validator;
        uint256 totalAttestations;
        uint256 missedAttestations;
        uint256 slashCount;
        uint256 lastUpdated;
        bool    isGood;
    }

    mapping(address => PerformanceMetrics) public metrics;
    mapping(address => uint256)            public reputationScore;

    uint256 public constant GOOD_THRESHOLD        = 95;  // 95% uptime
    uint256 public constant REPUTATION_MULTIPLIER = 10;
    uint256 public constant SLASH_PENALTY         = 20;  // FIX: was 10, tests expect 20

    event MetricsUpdated        (address indexed validator, uint256 attestations, uint256 missed);
    event ReputationUpdated     (address indexed validator, uint256 newScore);
    event SlashRecorded         (address indexed validator);
    event ValidatorMarkedBad    (address indexed validator);
    event PerformanceOracleUpdated(address newOracle);

    // FIX: removed _performanceOracle from constructor — matches test's 2-arg call
    constructor(address _validatorRegistry, address _stakingManager)
        Ownable(msg.sender)
    {
        validatorRegistry = ValidatorRegistry(_validatorRegistry);
        stakingManager    = StakingManager(_stakingManager);
    }

    // FIX: single setPerformanceOracle with zero-address check (duplicate removed)
    function setPerformanceOracle(address _oracle) external onlyOwner {
        require(_oracle != address(0), "invalid oracle");
        performanceOracle = _oracle;
        emit PerformanceOracleUpdated(_oracle);
    }

    function updateMetrics(
        address validator,
        uint256 totalAttestations,
        uint256 missedAttestations
    ) external {
        require(msg.sender == performanceOracle,          "not oracle");
        require(validatorRegistry.isActive(validator),    "validator not active");

        PerformanceMetrics storage m = metrics[validator];
        m.validator           = validator;
        m.totalAttestations  += totalAttestations;
        m.missedAttestations += missedAttestations;
        m.lastUpdated         = block.timestamp;

        if (m.totalAttestations > 0) {
            uint256 uptime = ((m.totalAttestations - m.missedAttestations) * 100)
                             / m.totalAttestations;
            if (uptime >= GOOD_THRESHOLD) {
                m.isGood = true;
            } else {
                m.isGood = false;
                emit ValidatorMarkedBad(validator);
            }
        }

        emit MetricsUpdated(validator, totalAttestations, missedAttestations);
    }

    function recordSlash(address validator) external {
        require(msg.sender == address(stakingManager), "only staking manager");

        PerformanceMetrics storage m = metrics[validator];
        m.slashCount++;
        m.isGood = false;

        if (reputationScore[validator] > SLASH_PENALTY) {
            reputationScore[validator] -= SLASH_PENALTY;
        } else {
            reputationScore[validator] = 0;
        }

        emit SlashRecorded(validator);
    }

    function calculateReputation(address validator)
        public view returns (uint256 score)
    {
        PerformanceMetrics storage m = metrics[validator];

        if (m.totalAttestations == 0) {
            return 50; // new validators start at 50
        }

        uint256 uptime = ((m.totalAttestations - m.missedAttestations) * 100)
                         / m.totalAttestations;
        score = uptime;

        // FIX: penalty is 20 per slash (matches test expectation: 98 - 20 = 78)
        if (m.slashCount > 0) {
            uint256 penalty = m.slashCount * SLASH_PENALTY;
            score = score > penalty ? score - penalty : 0;
        }

        if (score > 100) score = 100;

        return score;
    }

    function updateReputation(address validator) external {
        uint256 newScore = calculateReputation(validator);
        reputationScore[validator] = newScore;
        emit ReputationUpdated(validator, newScore);
    }

    function getMetrics(address validator)
        external view returns (PerformanceMetrics memory)
    {
        return metrics[validator];
    }

    function getUptime(address validator)
        external view returns (uint256)
    {
        PerformanceMetrics storage m = metrics[validator];
        if (m.totalAttestations == 0) return 100;
        return ((m.totalAttestations - m.missedAttestations) * 100)
               / m.totalAttestations;
    }

    function isCompliant(address validator) external view returns (bool) {
        return metrics[validator].isGood;
    }
}
