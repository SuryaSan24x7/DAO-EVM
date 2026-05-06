// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "./StakeToken.sol";
import "./ValidatorRegistry.sol";

contract StakingManager is Ownable, ReentrancyGuard, Pausable {
    StakeToken         public immutable token;
    ValidatorRegistry  public immutable registry;
    address            public slashingOracle;
    address payable    public treasury;

    uint256 public constant MIN_STAKE  = 1 ether;   // lower for testnet
    uint256 public constant COOLDOWN   = 2 days;
    uint256 public constant SLASH_BPS  = 500;        // 5%

    uint256 public totalStaked;
    mapping(address => uint256) public stakedBalance;   // per validator
    mapping(address => uint256) public pendingWithdraw;
    mapping(address => uint256) public unstakeTime;

    event Staked(address indexed staker, address indexed validator, uint256 amt);
    event UnstakeRequested(address indexed staker, uint256 amt);
    event Withdrawn(address indexed staker, uint256 amt);
    event Slashed(address indexed validator, uint256 penalty);

    constructor(
        address _token,
        address _registry,
        address _oracle,
        address payable _treasury
    ) Ownable(msg.sender) {
        token          = StakeToken(_token);
        registry       = ValidatorRegistry(_registry);
        slashingOracle = _oracle;
        treasury       = _treasury;
    }

    function stake(address validator)
        external payable nonReentrant whenNotPaused
    {
        require(msg.value >= MIN_STAKE, "below minimum");
        require(registry.isActive(validator), "validator not active");
        stakedBalance[validator] += msg.value;
        totalStaked              += msg.value;
        token.mint(msg.sender, msg.value);
        emit Staked(msg.sender, validator, msg.value);
    }

    function unstake(uint256 amt) external nonReentrant whenNotPaused {
        require(amt > 0, "zero amount");
        token.burn(msg.sender, amt);
        pendingWithdraw[msg.sender] += amt;
        unstakeTime[msg.sender]      = block.timestamp + COOLDOWN;
        totalStaked                 -= amt;
        emit UnstakeRequested(msg.sender, amt);
    }

    function withdraw() external nonReentrant {
        require(block.timestamp >= unstakeTime[msg.sender], "cooldown active");
        uint256 amt = pendingWithdraw[msg.sender];
        require(amt > 0, "nothing to withdraw");
        pendingWithdraw[msg.sender] = 0;
        (bool success, ) = payable(msg.sender).call{value: amt}("");
        require(success, "transfer failed");
        emit Withdrawn(msg.sender, amt);
    }

    function slash(address validator) external {
        require(msg.sender == slashingOracle, "not oracle");
        uint256 penalty = stakedBalance[validator] * SLASH_BPS / 10_000;
        stakedBalance[validator] -= penalty;
        totalStaked              -= penalty;
        (bool success, ) = treasury.call{value: penalty}("");
        require(success, "transfer failed");
        emit Slashed(validator, penalty);
    }

    function pause()   external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }
}