// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Faucet — Rate-limited ETH & ERC20 faucet
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address) external view returns (uint256);
}

contract Faucet {
    address public owner;
    uint256 public dripAmount;
    uint256 public cooldown;
    mapping(address => uint256) public lastDrip;
    uint256 public totalDrips;

    // ERC20 drips
    mapping(address => uint256) public tokenDripAmount;

    event Dripped(address indexed recipient, uint256 amount);
    event TokenDripped(address indexed recipient, address indexed token, uint256 amount);
    event DripAmountSet(uint256 amount);
    event CooldownSet(uint256 cooldown);
    event Funded(address indexed funder, uint256 amount);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }

    constructor(uint256 _dripAmount, uint256 _cooldown) {
        require(_dripAmount > 0, "zero drip");
        require(_cooldown >= 1 minutes, "cooldown too short");
        owner = msg.sender;
        dripAmount = _dripAmount;
        cooldown = _cooldown;
    }

    receive() external payable { emit Funded(msg.sender, msg.value); }

    function drip(address _to) external {
        require(_to != address(0), "zero address");
        require(block.timestamp >= lastDrip[_to] + cooldown, "cooldown active");
        require(address(this).balance >= dripAmount, "faucet empty");

        lastDrip[_to] = block.timestamp;
        totalDrips++;
        (bool ok,) = _to.call{value: dripAmount}("");
        require(ok, "transfer failed");
        emit Dripped(_to, dripAmount);
    }

    function dripToken(address _token, address _to) external {
        require(_token != address(0), "zero token");
        require(_to != address(0), "zero address");
        require(block.timestamp >= lastDrip[_to] + cooldown, "cooldown active");
        uint256 amount = tokenDripAmount[_token];
        require(amount > 0, "token not configured");
        require(IERC20(_token).balanceOf(address(this)) >= amount, "insufficient tokens");

        lastDrip[_to] = block.timestamp;
        totalDrips++;
        require(IERC20(_token).transfer(_to, amount), "transfer failed");
        emit TokenDripped(_to, _token, amount);
    }

    function setDripAmount(uint256 _amount) external onlyOwner {
        require(_amount > 0, "zero drip");
        dripAmount = _amount;
        emit DripAmountSet(_amount);
    }

    function setCooldown(uint256 _cd) external onlyOwner {
        require(_cd >= 1 minutes, "cooldown too short");
        cooldown = _cd;
        emit CooldownSet(_cd);
    }

    function setTokenDrip(address _token, uint256 _amount) external onlyOwner {
        require(_token != address(0), "zero token");
        tokenDripAmount[_token] = _amount;
    }

    function withdraw(uint256 _amount) external onlyOwner {
        require(_amount <= address(this).balance, "insufficient");
        (bool ok,) = owner.call{value: _amount}("");
        require(ok, "transfer failed");
    }

    function timeUntilDrip(address _user) external view returns (uint256) {
        uint256 next = lastDrip[_user] + cooldown;
        if (block.timestamp >= next) return 0;
        return next - block.timestamp;
    }
}
