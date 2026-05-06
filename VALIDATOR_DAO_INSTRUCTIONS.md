# Validator DAO System - Complete Instructions

## Overview

This is a comprehensive validator DAO system that enables decentralized validator registration, stake delegation, reward distribution, and governance. The system manages validators who can accept delegated stakes and earn commissions.

---

## Core System Architecture

### 1. **ValidatorRegistry** - Validator Management
**Location:** `contracts/ValidatorRegistry.sol`

#### Key Responsibilities:
- Register validators with public keys and commission rates
- Manage validator lifecycle (active, exit initiated, deregistered)
- Control exit process with unbonding period

#### Validator Structure:
```solidity
struct Validator {
    address operator;      // Validator's wallet address
    bytes   pubkey;        // Consensus layer public key
    uint16  commissionBps; // Commission in basis points (0-5000 = 0-50%)
    bool    active;        // Active status
    uint256 exitTime;      // When exit becomes finalized
}
```

#### Key Functions:

| Function | Role | Requirements |
|----------|------|--------------|
| `register(bytes pubkey, uint16 commission)` | Register as validator | Not already registered, commission ≤ 50% |
| `initiateExit()` | Start exit process | Currently active |
| `finalizeExit()` | Complete exit after unbonding | 7 days have passed since initiation |
| `isActive(address op)` | Check validator status | Public view |

#### Constants:
- **UNBONDING:** 7 days (time before exit finalizes)
- **MAX_COMMISSION:** 5000 basis points (50%)

#### State Management:
- `mapping(address => Validator) validators` - All registered validators

---

### 2. **StakingManager** - Stake & Slashing
**Location:** `contracts/StakingManager.sol`

#### Key Responsibilities:
- Accept ETH staking on validators
- Mint/burn StakeTokens for stakers
- Handle unstaking with cooldown period
- Execute validator slashing
- Pause/unpause operations for emergencies

#### Key Functions:

| Function | Role | Payable | Access |
|----------|------|---------|--------|
| `stake(address validator)` | Delegate ETH to validator | ✅ Yes | Public (when not paused) |
| `unstake(uint256 amt)` | Request unstaking | ❌ No | Public (when not paused) |
| `withdraw()` | Claim unstaked ETH after cooldown | ❌ No | Public |
| `slash(address validator)` | Penalize validator | ❌ No | Oracle only |
| `pause()` | Emergency pause | ❌ No | Owner only |
| `unpause()` | Resume operations | ❌ No | Owner only |

#### Constants:
- **MIN_STAKE:** 1 ether (testnet value)
- **COOLDOWN:** 2 days (before withdrawn can be claimed)
- **SLASH_BPS:** 500 basis points (5% penalty per slash)

#### Flow Diagrams:

**Staking Flow:**
```
User sends ETH
    ↓
Validator must be active
    ↓
StakeToken minted 1:1 with ETH
    ↓
stakedBalance[validator] updated
    ↓
Emit Staked event
```

**Unstaking Flow:**
```
User calls unstake(amount)
    ↓
StakeToken burned
    ↓
pendingWithdraw[user] += amount
    ↓
unstakeTime[user] = now + 2 days
    ↓
totalStaked -= amount
    ↓
Emit UnstakeRequested event
```

**Withdrawal Flow:**
```
User calls withdraw()
    ↓
Check: block.timestamp >= unstakeTime[user]
    ↓
Transfer ETH from pendingWithdraw
    ↓
Clear pendingWithdraw[user]
    ↓
Emit Withdrawn event
```

**Slashing Flow:**
```
Oracle calls slash(validator)
    ↓
Calculate penalty = staked * 5% (500 bps)
    ↓
Deduct from stakedBalance[validator]
    ↓
Transfer penalty to treasury
    ↓
Emit Slashed event
```

#### Security Mechanisms:
- **ReentrancyGuard:** Prevents reentrancy attacks in `stake()`, `unstake()`, `withdraw()`
- **Pausable:** Emergency stop for `stake()` and `unstake()`
- **Validator Check:** Stakes only go to active validators
- **Cooldown Period:** Prevents flash-loan style attacks

---

### 3. **RewardDistributor** - Epoch-Based Rewards
**Location:** `contracts/RewardDistribution.sol`

#### Key Responsibilities:
- Manage reward epochs (typically 1 day each)
- Accept reward deposits from external sources
- Distribute rewards proportionally to stake

#### Key Functions:

| Function | Role | Payable | Access |
|----------|------|---------|--------|
| `advanceEpoch()` | Move to next epoch, set rewards | ✅ Yes | Owner only |
| `claim(address validator)` | Claim rewards for staker on validator | ❌ No | Public |

#### Reward Distribution Logic:

```
For each unclaimed epoch:
    If no stakes in epoch, skip
    staker_reward = epoch_reward * (validator_stake / total_staked)
    
Total reward = sum of all staker_rewards
Send reward via low-level call
Update lastClaimed[staker] = current_epoch
```

#### State Tracking:
- `epoch` - Current epoch number
- `epochRewards[epoch]` - Total rewards for epoch
- `epochTotalStaked[epoch]` - Total staked amount in epoch
- `lastClaimed[staker]` - Last epoch user claimed from

#### Constants:
- **DEFAULT_EPOCH_DURATION:** 1 day

---

### 4. **StakeToken** - ERC20 Receipt Token
**Location:** `contracts/StakeToken.sol`

#### Key Responsibilities:
- Represent staked ETH as transferable tokens
- Allow stakers to trade their stake positions

#### Mint/Burn Control:
- Only StakingManager can mint/burn
- 1 StakeToken = 1 ETH staked

---

## Validator Logic Detailed Walkthrough

### Registration Phase

```
1. Validator calls ValidatorRegistry.register()
   - Provides public key and desired commission (0-50%)
   - Must not already be registered
   
2. ValidatorRegistry creates Validator struct
   - Sets active = true
   - Stores operator address, pubkey, commission
   
3. Validator ready to accept stakes
   - Can be seen in UI as active validator
   - Delegators can now stake with this validator
```

### Staking Phase

```
1. Delegator sees registered validator
2. Delegator calls StakingManager.stake(validator_address)
   - Sends minimum 1 ETH
   - Validator must be active
   
3. StakingManager processes:
   - Adds ETH to stakedBalance[validator]
   - Mints 1:1 StakeToken to delegator
   - Increases totalStaked
   
4. Rewards begin accumulating based on stake size
```

### Exit Phase

```
1. Validator decides to exit
   - Calls ValidatorRegistry.initiateExit()
   - Sets exitTime = now + 7 days
   - Validator still active during unbonding
   
2. After 7 days:
   - Validator calls ValidatorRegistry.finalizeExit()
   - Validator marked as inactive
   - No new stakes can go to this validator
   - Existing stakers must unstake
   
3. Delegators can unstake:
   - Call StakingManager.unstake(amount)
   - Must wait 2-day cooldown
   - Can then withdraw()
```

### Slashing Phase

```
1. Misbehavior detected off-chain
2. Oracle calls StakingManager.slash(validator)
   
3. System calculates:
   - penalty = validator_stake * 5% (500 bps)
   
4. Execution:
   - Penalty deducted from stakedBalance
   - Transferred to treasury
   - All delegators share the loss proportionally
   - If validator has 100 ETH staked:
     - 5 ETH penalty extracted
     - Each delegator gets proportional reduction
```

### Reward Distribution Phase

```
Daily (or custom interval):
1. Owner calls RewardDistributor.advanceEpoch()
   - Sends ETH rewards as payment
   - Creates new epoch
   - Stores total staked amount
   
2. Each delegator can call claim()
   - Calculates rewards for all unclaimed epochs
   - Formula: (my_validator_stake / total_staked_that_epoch) * epoch_rewards
   - Transfers ETH directly
```

---

## Commission System

### How Commissions Work:
1. Validator sets commission % at registration (0-50%)
2. Currently stored but NOT automatically deducted
3. **Integration Point:** Off-chain or via additional contract to split rewards between validator and delegators

### Example:
- Validator has 20% commission
- Epoch generates 100 ETH in rewards
- If validator has 50% of total stake:
  - Gross reward = 50 ETH
  - Validator commission = 50 * 20% = 10 ETH
  - Delegators get = 50 * 80% = 40 ETH (split by their stake amounts)

---

## Safety Features

### 1. **Validator Activation Checks**
```solidity
require(registry.isActive(validator), "validator not active");
```
- Prevents staking to inactive/exited validators
- Ensures delegators know validator is valid

### 2. **Unbonding Period**
- 7-day exit window allows validators to prove they're still operating
- Prevents instant exit with locked delegator funds

### 3. **Cooldown Period**
- 2-day cooldown on unstaking
- Prevents flash-loan style attacks
- Gives time to detect slashing

### 4. **Slashing Mechanism**
- Automatic 5% penalty on misbehavior
- Protects network security
- Penalizes entire stake pool (incentivizes selecting good validators)

### 5. **Pause/Unpause**
- Owner can pause staking/unstaking in emergency
- Prevents cascading failures
- Allows system updates

### 6. **Reentrancy Protection**
- `ReentrancyGuard` on all value transfers
- Prevents exploitation of state updates

---

## Missing Components to Implement

The following components should be added for a complete DAO system:

### 1. **GovernanceDAO** - Voting on system parameters
- Vote on reward rates
- Vote on slashing amounts
- Vote on cooldown/unbonding periods
- Emergency validator removal

### 2. **ValidatorPerformance** - Track validator behavior
- Uptime tracking
- Slashing history
- Reputation scoring
- Performance-based rewards

### 3. **SlashingAppeal** - Dispute resolution
- Appeal slashing decisions
- Multi-sig review
- Partial reversal mechanism

### 4. **CommissionSplitter** - Automatic reward splitting
- Split rewards between validator and delegators
- Based on commission percentages
- Automatic distribution

### 5. **ValidatorUpgrade** - Update validator settings
- Change commission
- Update public key
- Delegation pause/resume

---

## Integration Points

### External Dependencies:
- **Consensus Layer:** Public keys and validator status (manual input for now)
- **Oracle:** Off-chain slashing detection via `slashingOracle` address
- **Treasury:** Receives slashing penalties

### Frontend Integration:
1. Show all active validators from `ValidatorRegistry`
2. Display validator commission rate
3. Show current staked balance
4. Display pending rewards per delegator
5. Show cooldown countdown after unstaking

### Admin Operations:
1. Set slashing oracle address
2. Pause/unpause staking
3. Advance epochs with rewards
4. Manage treasury

---

## Attack Vectors & Mitigations

| Attack | Vector | Mitigation |
|--------|--------|-----------|
| Flash Loan | Stake/unstake in one block | 2-day cooldown on unstaking |
| Reentrancy | Re-enter during withdrawal | ReentrancyGuard on all transfers |
| Validator Escape | Exit with pending slashes | 7-day unbonding period |
| Double Stake | Register twice | Check `active` status |
| Oracle Manipulation | Malicious slashing | Centralized oracle (upgrade to multi-sig) |

---

## Deployment Checklist

- [ ] Deploy StakeToken
- [ ] Deploy ValidatorRegistry
- [ ] Deploy RewardDistributor
- [ ] Deploy StakingManager (initialize with all above)
- [ ] Transfer StakeToken ownership to StakingManager
- [ ] Set slashing oracle address
- [ ] Set treasury address
- [ ] Verify all links (StakingManager → StakeToken, ValidatorRegistry)
- [ ] Test registration → staking → rewards → slashing flow
- [ ] Deploy governance (when ready)

---

## Testing Coverage

See `test/forge/` directory for:
- `ValidatorRegistry.t.sol` - Registration, exit, deregistration
- `StakingManager.t.sol` - Staking, unstaking, slashing, pause/unpause
- `RewardDistribution.t.sol` - Epoch advancement, reward claiming
- `GovernanceDAO.t.sol` - Voting and proposal execution
- `ValidatorPerformance.t.sol` - Performance tracking
- `SlashingAppeal.t.sol` - Appeal process

---

## Future Enhancements

1. **Multi-sig governance** - Replace single owner
2. **Tiered commissions** - Variable rates based on performance
3. **Liquid staking derivative** - StakeToken as tradeable LST
4. **MEV sharing** - Automatic MEV distribution to stakers
5. **Cross-chain staking** - Bridge stake to multiple chains
6. **Insurance pool** - Protect against slashing
7. **Delegation rewards** - Bonus for early delegators
8. **Validator nodes API** - Direct client integration

---

## Configuration Parameters

All key parameters are defined as `public constant` in contracts:

```solidity
// ValidatorRegistry
UNBONDING = 7 days;
MAX_COMMISSION = 5000 bps; // 50%

// StakingManager
MIN_STAKE = 1 ether;
COOLDOWN = 2 days;
SLASH_BPS = 500; // 5%

// RewardDistributor
DEFAULT_EPOCH_DURATION = 1 day;
```

### To Modify:
Update constants and redeploy contracts (on testnet) or use upgradeable proxies (on mainnet).

---

## Security Notes

- **Centralized Oracle:** Current implementation uses single oracle. Upgrade to multi-sig for production.
- **No Upgrade Mechanism:** Contracts are immutable. Use proxy patterns for mainnet.
- **Simplistic Rewards:** No validator performance weighting. Add GovernanceDAO for complex logic.
- **Manual Key Management:** Public keys stored as bytes. Should integrate with consensus client data.

---

## Support & Troubleshooting

### Common Issues:

**"validator not active"**
- Cause: Validator not registered or already exited
- Fix: Register validator or choose different validator

**"cooldown active"**
- Cause: Trying to withdraw before 2-day period
- Fix: Wait for cooldown to pass (check `unstakeTime[user]`)

**"not oracle"**
- Cause: Non-oracle calling slash()
- Fix: Only oracle address can slash

**"contract paused"**
- Cause: Emergency pause is active
- Fix: Owner must call unpause()

---

## References

- OpenZeppelin Contracts: https://docs.openzeppelin.com/
- Solidity Docs: https://docs.soliditylang.org/
- Foundry: https://book.getfoundry.sh/
