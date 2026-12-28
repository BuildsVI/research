// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IETHR is IERC20 {
    // ---- Primary market ----------------------------------------------------

    /// @notice Mint ETHR by depositing WETH. Only whitelisted addresses (arbs).
    /// @param  wethIn   Amount of WETH the user is depositing.
    /// @param  minEthrOut Minimum ETHR expected; reverts if not met.
    /// @return ethrOut  ETHR minted.
    function mint(uint256 wethIn, uint256 minEthrOut, address receiver) external returns (uint256 ethrOut);

    /// @notice Redeem ETHR for WETH at the current redemption value.
    /// @param  ethrIn      ETHR to burn.
    /// @param  minWethOut  Minimum WETH expected.
    /// @return wethOut     WETH paid to receiver.
    function redeem(uint256 ethrIn, uint256 minWethOut, address receiver) external returns (uint256 wethOut);

    /// @notice Quote how much ETHR is minted for a given WETH input (no fees applied yet).
    function quoteMint(uint256 wethIn) external view returns (uint256);

    /// @notice Quote how much WETH a given ETHR input redeems for.
    function quoteRedeem(uint256 ethrIn) external view returns (uint256);

    /// @notice Per-ETHR redemption value (USD, 1e18). Mirrors Treasury.redemptionValue().
    function redemptionValue() external view returns (uint256);

    // ---- Access lists ------------------------------------------------------
    function setWhitelist(address account, bool ok) external;
    function setDenylist(address account, bool ok) external;
    function isWhitelisted(address account) external view returns (bool);
    function isDenylisted(address account) external view returns (bool);

    // ---- Fees & caps -------------------------------------------------------
    function setMintFeeBps(uint16 bps) external;
    function setRedeemFeeBps(uint16 bps) external;
    function setMintCap(uint256 newCap) external;

    function mintFeeBps() external view returns (uint16);
    function redeemFeeBps() external view returns (uint16);
    function mintCap() external view returns (uint256);

    // ---- Events -----------------------------------------------------------
    event Minted(address indexed receiver, uint256 wethIn, uint256 ethrOut, uint256 feeWeth);
    event Redeemed(address indexed receiver, uint256 ethrIn, uint256 wethOut, uint256 feeWeth);
    event WhitelistUpdated(address indexed account, bool ok);
    event DenylistUpdated(address indexed account, bool ok);
    event MintFeeUpdated(uint16 oldBps, uint16 newBps);
    event RedeemFeeUpdated(uint16 oldBps, uint16 newBps);
    event MintCapUpdated(uint256 oldCap, uint256 newCap);
}
