// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice Minimal time-lock for ERC-20 LP tokens. No admin, no fees, no upgrade.
/// A lock can only be withdrawn by its owner after `unlockAt`, and can only be extended.
contract LpLocker is ReentrancyGuard {
    using SafeERC20 for IERC20;

    struct Lock {
        address token;
        address owner;
        uint256 amount;
        uint64 unlockAt;
        bool withdrawn;
    }

    Lock[] public locks;
    mapping(address token => uint256[]) private _byToken;

    event Locked(uint256 indexed id, address indexed token, address indexed owner, uint256 amount, uint64 unlockAt);
    event Extended(uint256 indexed id, uint64 unlockAt);
    event OwnerChanged(uint256 indexed id, address owner);
    event Withdrawn(uint256 indexed id, address indexed to, uint256 amount);

    error NotOwner();
    error StillLocked();
    error BadTime();
    error Nothing();

    function lock(address token, uint256 amount, uint64 unlockAt, address owner) external nonReentrant returns (uint256 id) {
        if (unlockAt <= block.timestamp) revert BadTime();
        if (owner == address(0)) owner = msg.sender;
        uint256 before = IERC20(token).balanceOf(address(this));
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        uint256 received = IERC20(token).balanceOf(address(this)) - before;
        if (received == 0) revert Nothing();
        id = locks.length;
        locks.push(Lock(token, owner, received, unlockAt, false));
        _byToken[token].push(id);
        emit Locked(id, token, owner, received, unlockAt);
    }

    function extend(uint256 id, uint64 newUnlockAt) external {
        Lock storage l = locks[id];
        if (msg.sender != l.owner) revert NotOwner();
        if (newUnlockAt <= l.unlockAt) revert BadTime();
        l.unlockAt = newUnlockAt;
        emit Extended(id, newUnlockAt);
    }

    function transferLockOwnership(uint256 id, address newOwner) external {
        Lock storage l = locks[id];
        if (msg.sender != l.owner) revert NotOwner();
        if (newOwner == address(0)) revert NotOwner();
        l.owner = newOwner;
        emit OwnerChanged(id, newOwner);
    }

    function withdraw(uint256 id) external nonReentrant {
        Lock storage l = locks[id];
        if (msg.sender != l.owner) revert NotOwner();
        if (block.timestamp < l.unlockAt) revert StillLocked();
        if (l.withdrawn) revert Nothing();
        l.withdrawn = true;
        IERC20(l.token).safeTransfer(l.owner, l.amount);
        emit Withdrawn(id, l.owner, l.amount);
    }

    function locksOf(address token) external view returns (uint256[] memory) {
        return _byToken[token];
    }

    /// @notice LP of `token` currently locked (not withdrawn) and the earliest unlock among them.
    function lockedAmount(address token) external view returns (uint256 amount, uint64 earliestUnlock) {
        uint256[] storage ids = _byToken[token];
        for (uint256 i; i < ids.length; ++i) {
            Lock storage l = locks[ids[i]];
            if (l.withdrawn) continue;
            amount += l.amount;
            if (earliestUnlock == 0 || l.unlockAt < earliestUnlock) earliestUnlock = l.unlockAt;
        }
    }

    function count() external view returns (uint256) {
        return locks.length;
    }
}
