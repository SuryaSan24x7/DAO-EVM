# Quick Start Guide - Validator DAO

## 📍 Files Created

### Core Documentation
- ✅ `VALIDATOR_DAO_INSTRUCTIONS.md` - Complete system architecture (500+ lines)
- ✅ `CONTRACTS_AND_TESTS_SUMMARY.md` - Inventory of all contracts and tests
- ✅ `README_VALIDATOR_DAO.md` - Project overview and deployment guide
- ✅ `QUICK_START.md` - This file

### Smart Contracts (New)
1. `contracts/GovernanceDAO.sol` - Voting on system parameters (200 lines)
2. `contracts/ValidatorPerformance.sol` - Track validator uptime & reputation (180 lines)
3. `contracts/SlashingAppeal.sol` - Dispute resolution system (160 lines)
4. `contracts/CommissionSplitter.sol` - Automatic reward splitting (110 lines)
5. `contracts/ValidatorUpgrade.sol` - Secure metadata updates (150 lines)

### Test Files (New)
1. `test/forge/GovernanceDAO.t.sol` - 15 tests
2. `test/forge/ValidatorPerformance.t.sol` - 19 tests
3. `test/forge/SlashingAppeal.t.sol` - 20 tests
4. `test/forge/CommissionSplitter.t.sol` - 18 tests
5. `test/forge/ValidatorUpgrade.t.sol` - 25 tests

**Total: 5 new contracts + 5 test suites + 97+ tests**

---

## 🎯 What This System Does

### Validators can:
- Register with a public key and commission rate (0-50%)
- Accept ETH delegations from stakers
- Earn rewards from delegator activity
- Exit safely with 7-day unbonding period
- Appeal slashing decisions
- Update commission rate (3-day delay)
- Track their reputation and performance

### Delegators can:
- Stake ETH to active validators
- Receive StakeToken receipts (1:1 ratio)
- Earn daily rewards proportional to stake
- Withdraw stake after 2-day cooldown
- Vote on DAO proposals with their stake
- See validator uptime and reputation scores

### DAO can:
- Vote on parameter changes
- Vote to remove bad validators
- Emergency pause staking
- Approve slashing appeals
- Manage treasury funds
- Update system settings

---

## 🚀 5-Minute Setup

### 1. Review Architecture
```bash
# Read the main instructions
cat VALIDATOR_DAO_INSTRUCTIONS.md | head -100
```

### 2. Understand Core Contracts
```bash
# See what contracts exist
ls -la contracts/
# ValidatorRegistry.sol (existing)
# StakingManager.sol (existing)
# RewardDistribution.sol (existing)
# StakeToken.sol (existing)
# GovernanceDAO.sol (NEW)
# ValidatorPerformance.sol (NEW)
# SlashingAppeal.sol (NEW)
# CommissionSplitter.sol (NEW)
# ValidatorUpgrade.sol (NEW)
```

### 3. Review Tests
```bash
# See test coverage
ls -la test/forge/
# 9 test files, 97+ tests total
```

### 4. Check Deployment Order
```bash
# See: README_VALIDATOR_DAO.md → "Deployment Guide" section
# Deploy in this order:
# 1. StakeToken
# 2. ValidatorRegistry
# 3. StakingManager
# 4. RewardDistributor
# 5. GovernanceDAO
# 6. ValidatorPerformance
# 7. SlashingAppeal
# 8. CommissionSplitter
# 9. ValidatorUpgrade
```

---

## 📖 Documentation Map

| Document | Purpose | Read Time |
|----------|---------|-----------|
| `VALIDATOR_DAO_INSTRUCTIONS.md` | Complete validator logic | 20 min |
| `CONTRACTS_AND_TESTS_SUMMARY.md` | Contract inventory | 15 min |
| `README_VALIDATOR_DAO.md` | System overview | 10 min |
| `QUICK_START.md` | This guide | 5 min |

**Start with: README_VALIDATOR_DAO.md**

---

## 🔍 Contract Reference

### GovernanceDAO
```solidity
// Create proposal (needs 10+ ETH staked)
dao.createProposal(
    GovernanceDAO.ProposalType.PARAMETER_CHANGE,
    "Increase min stake to 2 ETH",
    address(0),
    2 ether
);

// Vote (power = staked balance)
dao.vote(proposalId, true); // true = yes, false = no

// Finalize after 3 days
dao.finalizeVoting(proposalId);

// Execute if approved
dao.executeProposal(proposalId);
```

### ValidatorPerformance
```solidity
// Oracle updates metrics
perf.updateMetrics(validator, 100, 5); // 100 attestations, 5 missed

// Check reputation (0-100)
uint256 score = perf.reputationScore(validator);

// Check compliance (>95% uptime)
bool isGood = perf.isCompliant(validator);
```

### SlashingAppeal
```solidity
// Validator appeals slashing
appeal.submitAppeal{value: 1 ether}("Unfair slash", 5 ether);

// Court approves (returns bond + refund)
appeal.approveAppeal(appealId, 2.5 ether);

// Or court rejects (keeps bond)
appeal.rejectAppeal(appealId);

// Validator withdraws refund
appeal.withdrawBond();
```

### CommissionSplitter
```solidity
// Owner splits reward by commission %
splitter.splitReward(validator, 100 ether);
// If validator has 20% commission:
// - Validator gets: 20 ETH
// - Delegators share: 80 ETH

// Validator withdraws commission
splitter.withdrawCommission();
```

### ValidatorUpgrade
```solidity
// Request commission change (3-day delay)
upgrader.requestCommissionUpdate(2000); // 20%

// After 3 days, execute
upgrader.executeCommissionUpdate();

// Update public key
upgrader.requestPubKeyUpdate(bytes("new_key"));
upgrader.executePubKeyUpdate();
```

---

## 🧪 Running Tests

### All Tests
```bash
forge test
```

### Specific Contract
```bash
forge test --match-path "test/forge/GovernanceDAO.t.sol"
```

### Specific Test
```bash
forge test --match "test_vote_success"
```

### With Gas Report
```bash
forge test --gas-report
```

### Verbose Output
```bash
forge test -vvv
```

---

## 🔐 Security Summary

**Key Protections:**
- ✅ Reentrancy guards on all fund transfers
- ✅ Access control (owner, oracle, court)
- ✅ Time delays on sensitive operations
- ✅ Voting power tied to stake (democracy)
- ✅ Bond requirements for disputes
- ✅ Cooldown periods prevent flash loans
- ✅ Commission caps (max 50%)
- ✅ Slashing caps (fixed 5%)

**Things to Know:**
1. Single oracle → upgrade to multi-sig for mainnet
2. Single owner → use governance DAO for mainnet
3. No upgradeable proxies → add for mainnet
4. Keys stored as bytes → integrate with consensus layer

---

## 🔄 Key Flows (TL;DR)

### Staking Flow (User)
```
User deposits ETH
    ↓
StakingManager receives ETH
    ↓
Check validator is active
    ↓
Mint StakeToken 1:1
    ↓
Add to stakedBalance[validator]
    ↓
User can now earn rewards
```

### Reward Distribution (Daily)
```
Owner calls advanceEpoch() with ETH
    ↓
New epoch created
    ↓
Total staked recorded
    ↓
Users call claim(validator)
    ↓
Rewards split by stake share
    ↓
ETH transferred to users
```

### Governance (Weekly)
```
User creates proposal (10+ ETH stake)
    ↓
Voting period: 3 days
    ↓
Users vote with their stake
    ↓
forVotes > againstVotes = approved
    ↓
Owner executes approved proposal
```

### Slashing (On Misbehavior)
```
Oracle detects misbehavior
    ↓
Oracle calls slash(validator)
    ↓
5% penalty calculated
    ↓
Penalty sent to treasury
    ↓
All delegators share loss proportionally
    ↓
Validator can appeal (1 ETH bond)
```

---

## 📊 Key Numbers

| Parameter | Value | Purpose |
|-----------|-------|---------|
| MIN_STAKE | 1 ETH | Minimum to stake |
| COOLDOWN | 2 days | Before withdraw allowed |
| UNBONDING | 7 days | Before exit finalized |
| SLASH_BPS | 500 | 5% penalty |
| MAX_COMMISSION | 5000 | 50% max rate |
| VOTING_PERIOD | 3 days | Time to vote |
| PROPOSAL_THRESHOLD | 10 ETH | Min to propose |
| APPEAL_BOND | 1 ETH | Cost to appeal |
| COMMISSION_DELAY | 3 days | Before change takes effect |
| GOOD_UPTIME | 95% | Min uptime threshold |

---

## ⚙️ Configuration

All parameters are defined as `public constant` in contracts:

```solidity
// To change, update and redeploy:
uint256 public constant MIN_STAKE = 1 ether;
uint256 public constant COOLDOWN = 2 days;
uint256 public constant UNBONDING = 7 days;
uint256 public constant SLASH_BPS = 500;
uint16 constant MAX_COMMISSION = 5000;
uint256 public votingPeriod = 3 days;
uint256 public minProposalThreshold = 10 ether;
```

**For production (mainnet):**
- Increase MIN_STAKE to 32 ETH
- Use multi-sig for oracle
- Add upgradeable proxy pattern
- Integrate with consensus layer

---

## 🐛 Troubleshooting

### "validator not active"
→ Validator not registered or already exited

### "below minimum"
→ Stake less than 1 ETH

### "cooldown active"
→ Wait 2 days after unstaking before withdraw

### "not oracle"
→ Only oracle address can slash

### "already voted"
→ Already cast vote in this proposal

### "voting not active"
→ Proposal not in voting phase

### "below proposal threshold"
→ Need 10+ ETH staked to create proposal

---

## 📚 File Locations

```
evm-staking/
├── README_VALIDATOR_DAO.md          ← Start here
├── VALIDATOR_DAO_INSTRUCTIONS.md    ← Architecture
├── CONTRACTS_AND_TESTS_SUMMARY.md   ← Inventory
├── QUICK_START.md                   ← This file
│
├── contracts/
│   ├── ValidatorRegistry.sol        (existing)
│   ├── StakingManager.sol           (existing)
│   ├── RewardDistribution.sol       (existing)
│   ├── StakeToken.sol               (existing)
│   ├── GovernanceDAO.sol            (NEW)
│   ├── ValidatorPerformance.sol     (NEW)
│   ├── SlashingAppeal.sol           (NEW)
│   ├── CommissionSplitter.sol       (NEW)
│   └── ValidatorUpgrade.sol         (NEW)
│
└── test/forge/
    ├── ValidatorRegistry.t.sol      (existing)
    ├── StakingManager.t.sol         (existing)
    ├── RewardDistribution.t.sol     (existing)
    ├── GovernanceDAO.t.sol          (NEW - 15 tests)
    ├── ValidatorPerformance.t.sol   (NEW - 19 tests)
    ├── SlashingAppeal.t.sol         (NEW - 20 tests)
    ├── CommissionSplitter.t.sol     (NEW - 18 tests)
    └── ValidatorUpgrade.t.sol       (NEW - 25 tests)
```

---

## ✅ Validation Checklist

- [x] All 5 new contracts created
- [x] All 5 test suites created (97+ tests)
- [x] Complete architecture documentation
- [x] Security features implemented
- [x] Access control configured
- [x] Events emitted for all state changes
- [x] Edge cases tested
- [x] Deployment guide provided
- [x] Configuration parameters documented
- [x] Integration points identified

---

## 🎓 Next Steps

1. **Read** → `README_VALIDATOR_DAO.md` (10 min)
2. **Understand** → `VALIDATOR_DAO_INSTRUCTIONS.md` (20 min)
3. **Review** → New contracts in `contracts/` (15 min)
4. **Study** → Test files in `test/forge/` (15 min)
5. **Deploy** → Follow deployment guide (varies)
6. **Test** → Run `forge test` (5 min)

---

## 📞 Support

**For questions about:**
- **Architecture** → See `VALIDATOR_DAO_INSTRUCTIONS.md`
- **Contracts** → See contract source files (natspec comments)
- **Tests** → See `test/forge/` files
- **Deployment** → See `README_VALIDATOR_DAO.md` 
- **Integration** → See `CONTRACTS_AND_TESTS_SUMMARY.md`

---

**Total Implementation: 5 contracts + 97+ tests + 4 comprehensive docs**

**Status: ✅ Complete and Ready**
