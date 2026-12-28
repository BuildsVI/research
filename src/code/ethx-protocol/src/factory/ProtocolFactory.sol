// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {ETHX}             from "../core/ETHX.sol";

import {ETHXDeployer}     from "./ETHXDeployer.sol";
import {TreasuryDeployer} from "./TreasuryDeployer.sol";
import {ETHRDeployer}     from "./ETHRDeployer.sol";
import {SETHRDeployer}    from "./SETHRDeployer.sol";
import {EngineDeployer}   from "./EngineDeployer.sol";
import {SupportDeployer}  from "./SupportDeployer.sol";

/// @title  ProtocolFactory
/// @notice Coordinator that materializes the whole protocol under the ETHX
///         hub in one transaction. Each module type is created by its own
///         sub-deployer (each well under the 24KB EIP-170 limit). ETHX is
///         deployed first by `ETHXDeployer`, which is therefore the only
///         address authorised to call `registerModule` / `finalize` on it.
///
/// @dev    After `deploy()` returns:
///           1. Every module address is recorded inside ETHX (immutable).
///           2. The initial ETHX supply has been distributed.
///           3. ETHX is finalized — no more registrations possible, ever.
///           4. Neither the factory nor any sub-deployer has remaining power
///              over the deployed instance.
///         The governor still needs to perform two post-deploy actions:
///           (a) `ETHR.setWhitelist(yieldDistributor, true)` so the
///               distributor can mint ETHR against harvested WETH.
///           (b) `Treasury.addAdapter(aaveAdapter, 10_000)` to route TVL.
contract ProtocolFactory {
    struct DeployParams {
        // Token metadata
        string  ethxName; string ethxSymbol;
        string  ethrName; string ethrSymbol;
        string  sEthrName; string sEthrSymbol;

        // Governance
        address governor;
        address guardian;
        address perfFeeReceiver;

        // External addresses
        address weth;
        address aaveV3Pool;
        address ethUsdFeed;
        address swapRouter;
        address bufferReserve;

        // Parameters
        uint64  pegEpochLength;
        uint16  initialDividendBps;
        uint64  atmEpochLength;
        uint256 atmEpochIssueCap;
        uint64  sethrCooldown;
        uint64  sethrVesting;
        uint16  bufferTargetMonths;

        // Initial supply distribution for ETHX
        address[] ethxInitialHolders;
        uint256[] ethxInitialAmounts;
    }

    struct Deployment {
        address ethx;
        address treasury;
        address ethr;
        address sETHR;
        address yieldDistributor;
        address pegController;
        address juniorATM;
        address navOracle;
        address buffer;
        address aaveAdapter;
    }

    ETHXDeployer     public immutable ethxDeployer;
    TreasuryDeployer public immutable treasuryDeployer;
    ETHRDeployer     public immutable ethrDeployer;
    SETHRDeployer    public immutable sethrDeployer;
    EngineDeployer   public immutable engineDeployer;
    SupportDeployer  public immutable supportDeployer;

    event Deployed(Deployment d);

    /// @dev Sub-deployers are passed in pre-built. The deploy script wires
    ///      them up; doing it this way keeps the factory's initcode under
    ///      the 49152-byte Shanghai EIP-3860 limit.
    constructor(
        ETHXDeployer ethxDeployer_,
        TreasuryDeployer treasuryDeployer_,
        ETHRDeployer ethrDeployer_,
        SETHRDeployer sethrDeployer_,
        EngineDeployer engineDeployer_,
        SupportDeployer supportDeployer_
    ) {
        ethxDeployer     = ethxDeployer_;
        treasuryDeployer = treasuryDeployer_;
        ethrDeployer     = ethrDeployer_;
        sethrDeployer    = sethrDeployer_;
        engineDeployer   = engineDeployer_;
        supportDeployer  = supportDeployer_;
    }

    function deploy(DeployParams calldata p) external returns (Deployment memory d) {
        // ---- Core token (hub) --------------------------------------------
        d.ethx = ethxDeployer.deployETHX(p.ethxName, p.ethxSymbol, p.governor, p.guardian);

        // ---- Other core contracts ----------------------------------------
        d.treasury = treasuryDeployer.deployTreasury(d.ethx, p.weth, p.perfFeeReceiver);
        d.ethr     = ethrDeployer.deployETHR(p.ethrName, p.ethrSymbol, d.ethx, p.weth);
        d.sETHR    = sethrDeployer.deploySETHR(p.sEthrName, p.sEthrSymbol, d.ethx, d.ethr, p.sethrCooldown, p.sethrVesting);

        // ---- Support modules ---------------------------------------------
        (d.navOracle, d.buffer, d.aaveAdapter) = supportDeployer.deploySupport(
            SupportDeployer.SupportParams({
                ethx:                d.ethx,
                weth:                p.weth,
                ethUsdFeed:          p.ethUsdFeed,
                aaveV3Pool:          p.aaveV3Pool,
                bufferReserve:       p.bufferReserve,
                bufferTargetMonths:  p.bufferTargetMonths
            })
        );

        // ---- Engine modules ----------------------------------------------
        (d.yieldDistributor, d.pegController, d.juniorATM) = engineDeployer.deployEngine(
            EngineDeployer.EngineParams({
                ethx:               d.ethx,
                weth:               p.weth,
                swapRouter:         p.swapRouter,
                pegEpochLength:     p.pegEpochLength,
                initialDividendBps: p.initialDividendBps,
                atmEpochLength:     p.atmEpochLength,
                atmEpochIssueCap:   p.atmEpochIssueCap
            })
        );

        // ---- Register everything in ETHX + finalize ----------------------
        bytes32[] memory ids   = new bytes32[](8);
        address[] memory addrs = new address[](8);
        ETHX e = ETHX(d.ethx);
        ids[0] = e.NAV_ORACLE();         addrs[0] = d.navOracle;
        ids[1] = e.TREASURY();           addrs[1] = d.treasury;
        ids[2] = e.ETHR();               addrs[2] = d.ethr;
        ids[3] = e.SETHR();              addrs[3] = d.sETHR;
        ids[4] = e.YIELD_DISTRIBUTOR();  addrs[4] = d.yieldDistributor;
        ids[5] = e.PEG_CONTROLLER();     addrs[5] = d.pegController;
        ids[6] = e.JUNIOR_ATM();         addrs[6] = d.juniorATM;
        ids[7] = e.BUFFER();             addrs[7] = d.buffer;

        ethxDeployer.registerAndFinalize(
            d.ethx, ids, addrs, p.ethxInitialHolders, p.ethxInitialAmounts
        );

        emit Deployed(d);
    }
}
