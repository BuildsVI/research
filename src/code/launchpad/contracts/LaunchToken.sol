// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice Fixed-supply ERC-20 created by LaunchFactory. No mint, no pause, no blacklist.
/// Optional buy/sell tax (max 5% each, paid in tokens to `feeWallet`) and optional max wallet.
/// The owner (the wallet that launched it) can only LOWER taxes, lift the max wallet, change the
/// fee wallet, or renounce. Nobody can raise taxes or stop transfers.
contract LaunchToken is ERC20 {
    uint16 public constant MAX_TAX_BPS = 500;

    struct Config {
        string name;
        string symbol;
        uint256 supply;
        address owner;
        address feeWallet;
        uint16 buyTaxBps;
        uint16 sellTaxBps;
        uint16 maxWalletBps; // 0 = no limit
        address router;
    }

    address public immutable launcher;
    address public owner;
    address public pair;
    address public feeWallet;
    uint16 public buyTaxBps;
    uint16 public sellTaxBps;
    uint256 public maxWallet;
    mapping(address => bool) public isExempt;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event TaxesLowered(uint16 buyTaxBps, uint16 sellTaxBps);
    event LimitsRemoved();
    event FeeWalletChanged(address feeWallet);
    event ExemptSet(address indexed account, bool exempt);

    error NotOwner();
    error NotLauncher();
    error TaxTooHigh();
    error OnlyLower();
    error MaxWalletExceeded();
    error ZeroAddress();
    error PairSet();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(Config memory c) ERC20(c.name, c.symbol) {
        if (c.buyTaxBps > MAX_TAX_BPS || c.sellTaxBps > MAX_TAX_BPS) revert TaxTooHigh();
        if ((c.buyTaxBps > 0 || c.sellTaxBps > 0) && c.feeWallet == address(0)) revert ZeroAddress();
        launcher = msg.sender;
        owner = c.owner;
        feeWallet = c.feeWallet;
        buyTaxBps = c.buyTaxBps;
        sellTaxBps = c.sellTaxBps;
        if (c.maxWalletBps > 0) maxWallet = (c.supply * c.maxWalletBps) / 10_000;
        isExempt[msg.sender] = true;
        isExempt[c.owner] = true;
        isExempt[c.router] = true;
        isExempt[address(this)] = true;
        if (c.feeWallet != address(0)) isExempt[c.feeWallet] = true;
        _mint(msg.sender, c.supply);
        emit OwnershipTransferred(address(0), c.owner);
    }

    /// @notice Called once by the factory right after it creates the pool.
    function setPair(address pair_) external {
        if (msg.sender != launcher) revert NotLauncher();
        if (pair != address(0)) revert PairSet();
        pair = pair_;
    }

    function lowerTaxes(uint16 buyBps, uint16 sellBps) external onlyOwner {
        if (buyBps > buyTaxBps || sellBps > sellTaxBps) revert OnlyLower();
        buyTaxBps = buyBps;
        sellTaxBps = sellBps;
        emit TaxesLowered(buyBps, sellBps);
    }

    function removeLimits() external onlyOwner {
        maxWallet = 0;
        emit LimitsRemoved();
    }

    function setFeeWallet(address w) external onlyOwner {
        if (w == address(0)) revert ZeroAddress();
        feeWallet = w;
        isExempt[w] = true;
        emit FeeWalletChanged(w);
    }

    function setExempt(address account, bool exempt) external onlyOwner {
        isExempt[account] = exempt;
        emit ExemptSet(account, exempt);
    }

    function renounceOwnership() external onlyOwner {
        emit OwnershipTransferred(owner, address(0));
        owner = address(0);
    }

    function _update(address from, address to, uint256 value) internal override {
        address p = pair;
        if (p != address(0) && from != address(0) && to != address(0) && !isExempt[from] && !isExempt[to]) {
            uint256 fee;
            if (from == p) fee = (value * buyTaxBps) / 10_000;
            else if (to == p) fee = (value * sellTaxBps) / 10_000;
            if (fee > 0) {
                super._update(from, feeWallet, fee);
                value -= fee;
            }
            if (maxWallet > 0 && to != p && balanceOf(to) + value > maxWallet) revert MaxWalletExceeded();
        }
        super._update(from, to, value);
    }
}
