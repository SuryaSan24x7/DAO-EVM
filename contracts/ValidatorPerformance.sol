// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./ValidatorRegistry.sol";
import "./StakingManager.sol";

/**
 * @title ValidatorPerformance
 * @notice Tracks validator uptime, slashing history, and reputation
 * @dev Used for:
 *      - Monitoring validator performance
 *      - Calculating reputation score
 *      - Rewarding good validators
 *      - Identifying problematic validators
 */
contract ValidatorPerformance is Ownable {
    ValidatorRegistry public immutable validatorRegistry;
    StakingManager public immutable stakingManager;

    address public performanceOracle;

    struct PerformanceMetrics {
        address validator;
        uint256 totalAttestations;
        uint256 missedAttestations;
        uint256 slashCount;
        uint256 lastUpdated;
        bool isGood; // True if performance is acceptable
    }

    mapping(address => PerformanceMetrics) public metrics;
    mapping(address => uint256) public reputationScore; // 0-100

    uint256 public constant GOOD_THRESHOLD = 95; // 95% uptime
    uint256 public constant REPUTATION_MULTIPLIER = 10; // Score multiplier

    event MetricsUpdated(
        address indexed validator,
        uint256 attestations,
        uint256 missed
    );

    event ReputationUpdated(address indexed validator, uint256 newScore);
    event SlashRecorded(address indexed validator);
    event ValidatorMarkedBad(address indexed validator);
    event PerformanceOracleUpdated(address newOracle);

    constructor(address _validatorRegistry, address _stakingManager, address _performanceOracle)
        Ownable(msg.sender)
    {
        validatorRegistry = ValidatorRegistry(_validatorRegistry);
        stakingManager = StakingManager(_stakingManager);
        performanceOracle = _performanceOracle;
    }

    function setPerformanceOracle(address _performanceOracle) external onlyOwner {
        require(_performanceOracle != address(0), "invalid oracle");
        performanceOracle = _performanceOracle;
        emit PerformanceOracleUpdated(_performanceOracle);
    }

    /**
     * @notice Update validator performance metrics
     * @param validator Address of validator
     * @param totalAttestations Total attestations in period
     * @param missedAttestations Number of missed attestations
     */
    function updateMetrics(
        address validator,
        uint256 totalAttestations,
        uint256 missedAttestations
    ) external {
        require(msg.sender == performanceOracle, "not oracle");
        require(validatorRegistry.isActive(validator), "validator not active");

        PerformanceMetrics storage m = metrics[validator];
        m.validator = validator;
        m.totalAttestations += totalAttestations;
        m.missedAttestations += missedAttestations;
        m.lastUpdated = block.timestamp;

        // Calculate uptime
        if (m.totalAttestations > 0) {
            uint256 uptime = ((m.totalAttestations - m.missedAttestations) *
                100) / m.totalAttestations;
            
            if (uptime >= GOOD_THRESHOLD) {
                m.isGood = true;
            } else {
                m.isGood = false;
                emit ValidatorMarkedBad(validator);
            }
        }

        emit MetricsUpdated(validator, totalAttestations, missedAttestations);
    }

    /**
     * @notice Record slashing event for validator
     * @param validator Address of slashed validator
     */
    function recordSlash(address validator) external {
        require(msg.sender == address(stakingManager), "only staking manager");
        
        PerformanceMetrics storage m = metrics[validator];
        m.slashCount++;
        m.isGood = false;

        // Reduce reputation on slash
        if (reputationScore[validator] > 20) {
            reputationScore[validator] -= 20;
        }

        emit SlashRecorded(validator);
    }

    /**
     * @notice Calculate reputation score based on performance
     * @param validator Address of validator
     * @return score Reputation score (0-100)
     */
    function calculateReputation(address validator)
        public
        view
        returns (uint256 score)
    {
        PerformanceMetrics storage m = metrics[validator];

        if (m.totalAttestations == 0) {
            return 50; // New validators start at 50
        }

        // Base score from uptime
        uint256 uptime = ((m.totalAttestations - m.missedAttestations) * 100) /
            m.totalAttestations;
        score = uptime; // 0-100 from uptime

        // Slash penalty
        if (m.slashCount > 0) {
            uint256 penalty = m.slashCount * 10;
            score = score > penalty ? score - penalty : 0;
        }

        // Bonus for consistency
        if (uptime >= GOOD_THRESHOLD && m.slashCount == 0) {
            score = score > 100 ? 100 : score;
        }

        return score;
    }

    /**
     * @notice Update reputation score for validator
     * @param validator Address of validator
     */
    function updateReputation(address validator) external {
        uint256 newScore = calculateReputation(validator);
        reputationScore[validator] = newScore;
        emit ReputationUpdated(validator, newScore);
    }

    /**
     * @notice Get validator performance metrics
     * @param validator Address of validator
     * @return metrics Performance metrics struct
     */
    function getMetrics(address validator)
        external
        view
        returns (PerformanceMetrics memory)
    {
        return metrics[validator];
    }

    /**
     * @notice Get validator uptime percentage
     * @param validator Address of validator
     * @return uptime Uptime as percentage (0-100)
     */
    function getUptime(address validator)
        external
        view
        returns (uint256 uptime)
    {
        PerformanceMetrics storage m = metrics[validator];
        if (m.totalAttestations == 0) {
            return 100;
        }
        return ((m.totalAttestations - m.missedAttestations) * 100) /
            m.totalAttestations;
    }


    /**
     * @notice Check if validator meets minimum performance standards
     * @param validator Address of validator
     * @return isCompliant True if validator is compliant
     */
    function isCompliant(address validator) external view returns (bool) {
        return metrics[validator].isGood;
    }
}
