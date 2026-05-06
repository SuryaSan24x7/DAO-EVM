// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./StakingManager.sol";
import "./ValidatorRegistry.sol";

/**
 * @title SlashingAppeal
 * @notice Manages appeals against slashing decisions
 */
contract SlashingAppeal is Ownable, ReentrancyGuard {

    // ─── Types ────────────────────────────────────────────────────────────────

    enum AppealStatus { PENDING, APPROVED, REJECTED }

    struct Appeal {
        uint256      id;
        address      validator;
        string       reason;
        uint256      slashAmount;
        uint256      timestamp;
        AppealStatus status;
        bool         bondReturned;
    }

    // ─── State ────────────────────────────────────────────────────────────────

    StakingManager    public immutable sm;
    ValidatorRegistry public immutable reg;

    address public appealCourt;
    uint256 public appealBond  = 1 ether;
    uint256 public appealCount;

    mapping(uint256 => Appeal)  public appeals;
    /// @dev claimable bond — only populated on APPROVAL, stays 0 on REJECT (forfeited)
    mapping(address => uint256) public pendingBond;

    // ─── Events ───────────────────────────────────────────────────────────────

    event AppealSubmitted   (uint256 indexed id, address indexed validator, uint256 slashAmount);
    event AppealApproved    (uint256 indexed id, uint256 refundAmount);
    event AppealRejected    (uint256 indexed id);
    event SlashingReversed  (address indexed validator, uint256 amount);
    event BondWithdrawn     (address indexed validator, uint256 amount);
    event AppealCourtUpdated(address newCourt);
    event BondUpdated       (uint256 newBond);

    // ─── Modifier ─────────────────────────────────────────────────────────────

    modifier onlyAppealCourt() {
        require(msg.sender == appealCourt, "not appeal court");
        _;
    }

    // ─── Constructor ──────────────────────────────────────────────────────────

    /// 2-arg constructor — matches test: new SlashingAppeal(address(sm), address(reg))
    constructor(address _sm, address _reg) Ownable(msg.sender) {
        sm  = StakingManager(_sm);
        reg = ValidatorRegistry(_reg);
    }

    // ─── Admin ────────────────────────────────────────────────────────────────

    function setAppealCourt(address _court) external onlyOwner {
        require(_court != address(0), "invalid court");
        appealCourt = _court;
        emit AppealCourtUpdated(_court);
    }

    function setAppealBond(uint256 _bond) external onlyOwner {
        appealBond = _bond;
        emit BondUpdated(_bond);
    }

    // ─── Core ─────────────────────────────────────────────────────────────────

    function submitAppeal(string calldata reason, uint256 slashAmount)
        external payable nonReentrant
    {
        require(msg.value == appealBond,  "incorrect bond amount");
        require(reg.isActive(msg.sender), "not active validator");
        require(bytes(reason).length > 0, "reason required");

        uint256 id = ++appealCount;
        appeals[id] = Appeal({
            id:           id,
            validator:    msg.sender,
            reason:       reason,
            slashAmount:  slashAmount,
            timestamp:    block.timestamp,
            status:       AppealStatus.PENDING,
            bondReturned: false
        });

        emit AppealSubmitted(id, msg.sender, slashAmount);
    }

    function approveAppeal(uint256 id, uint256 refundAmount)
        external onlyAppealCourt
    {
        Appeal storage a = appeals[id];
        require(a.status == AppealStatus.PENDING, "not pending");
        require(refundAmount <= a.slashAmount,    "excess refund");

        a.status       = AppealStatus.APPROVED;
        a.bondReturned = true;

        // Bond becomes claimable
        pendingBond[a.validator] += appealBond;

        if (refundAmount > 0) {
            emit SlashingReversed(a.validator, refundAmount);
        }

        emit AppealApproved(id, refundAmount);
    }

    function rejectAppeal(uint256 id) external onlyAppealCourt {
        Appeal storage a = appeals[id];
        require(a.status == AppealStatus.PENDING, "not pending");
        a.status = AppealStatus.REJECTED;
        // Bond is forfeited — stays in contract, pendingBond untouched
        emit AppealRejected(id);
    }

    function withdrawBond() external nonReentrant {
        uint256 amt = pendingBond[msg.sender];
        require(amt > 0, "no pending bond");
        pendingBond[msg.sender] = 0;
        (bool ok,) = payable(msg.sender).call{value: amt}("");
        require(ok, "transfer failed");
        emit BondWithdrawn(msg.sender, amt);
    }

    // ─── Views ────────────────────────────────────────────────────────────────

    function getAppeal(uint256 id) external view returns (Appeal memory) {
        return appeals[id];
    }

    function getPendingAppealCount(address validator)
        external view returns (uint256 count)
    {
        for (uint256 i = 1; i <= appealCount; i++) {
            if (appeals[i].validator == validator &&
                appeals[i].status    == AppealStatus.PENDING)
                count++;
        }
    }

    receive() external payable {}
}
