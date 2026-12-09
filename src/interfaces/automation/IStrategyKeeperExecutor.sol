// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import {IKeeperExecutorBase} from "./IKeeperExecutorBase.sol";

/**
 * @title IStrategyKeeperExecutor
 * @notice Keeper executor for strategy actions, driven by an external
 *         automation network.
 * @dev Amounts are never taken from the action id — recomputed at execution time.
 *      `StrategyUpkeepPerformed.amount` is the Controller return (achieved) for
 *      deposit/withdraw/harvest; ProvideExitLiquidity emits the recomputed top-up
 *      (`sendValue` is all-or-nothing). A 0 amount is a successful no-op, not a revert.
 */
interface IStrategyKeeperExecutor is IKeeperExecutorBase {
    enum StrategyAction {
        None,
        Rebalance,
        WithdrawShortfall,
        DepositExcess,
        HarvestPerformanceFees,
        Sync,
        ProvideExitLiquidity
    }

    event ControllerReserveETHChanged(uint256 oldReserve, uint256 newReserve);
    event MinDepositETHChanged(uint256 oldMinDeposit, uint256 newMinDeposit);
    event MinWithdrawETHChanged(uint256 oldMinWithdraw, uint256 newMinWithdraw);
    event MinHarvestETHChanged(uint256 oldMinHarvest, uint256 newMinHarvest);
    event SyncIntervalChanged(uint256 oldInterval, uint256 newInterval);
    event ExitLiquidityTargetETHChanged(uint256 oldTarget, uint256 newTarget);
    event MinExitLiquidityTopUpETHChanged(uint256 oldMin, uint256 newMin);
    /// @notice Emitted after a strategy upkeep succeeds.
    /// @param action The action executed.
    /// @param amount ETH actually moved (0 for Rebalance/Sync). Harvest emits the settled
    ///        `feeETHEquivalent`. A zero amount is a successful no-op (partial/empty SM
    ///        batch), not a revert.
    event StrategyUpkeepPerformed(StrategyAction indexed action, uint256 amount);

    error KeeperExecutorNoUpkeepNeeded();
    error KeeperExecutorUnknownAction();
    error KeeperExecutorInvalidConfig();

    /// @notice Keeper execution entrypoint (allowlisted caller; no params by design)
    function perform(uint8 action) external;

    function setControllerReserveETH(uint256 _controllerReserveETH) external;
    function setMinDepositETH(uint256 _minDepositETH) external;
    function setMinWithdrawETH(uint256 _minWithdrawETH) external;
    function setMinHarvestETH(uint256 _minHarvestETH) external;
    function setSyncInterval(uint256 _syncInterval) external;
    function setExitLiquidityTargetETH(uint256 _exitLiquidityTargetETH) external;
    function setMinExitLiquidityTopUpETH(uint256 _minExitLiquidityTopUpETH) external;

    function controllerReserveETH() external view returns (uint256);
    function minDepositETH() external view returns (uint256);
    function minWithdrawETH() external view returns (uint256);
    function minHarvestETH() external view returns (uint256);
    function syncInterval() external view returns (uint256);
    function lastSyncAt() external view returns (uint256);
    function exitLiquidityTargetETH() external view returns (uint256);
    function minExitLiquidityTopUpETH() external view returns (uint256);
    /// @notice Estimates the ETH the Controller should reserve for in-window priced batches.
    /// @dev The estimate uses each scanned batch's remaining token total and final price.
    ///      It deducts tokens for slippage failures found among the first `MAX_USERS_COST_SCAN`
    ///      unprocessed requests per batch. A failure beyond that limit can overstate funding
    ///      needs and leave excess ETH idle on the Controller.
    ///      The estimate equals `liveRedemptionOffsets().liabilityETH` when both scans cover
    ///      the same batches and the keeper deducts zero tokens for slippage.
    function pendingRedemptionNeedsETH() external view returns (uint256 needsETH);

    /**
     * @notice Fallback / cross-check view (gas-bounded scan). Also the decision
     *         engine behind `checker()`.
     * @return action Recommended action
     * @return amount Estimated ETH amount for the action (0 for Rebalance/Sync)
     */
    function strategyUpkeepStatus() external view returns (StrategyAction action, uint256 amount);

    /// @notice On-chain checker; execPayload targets `perform`
    function checker() external view returns (bool canExec, bytes memory execPayload);

    /// @notice Gas-bounded scan of priced batches. Aliased from `ExitQueueLimits.MAX_LIVE_PRICED_BATCHES`.
    function MAX_BATCH_SCAN() external pure returns (uint256);
    /// @notice Gas bound on the per-user slippage-close scan of each priced batch.
    function MAX_USERS_COST_SCAN() external pure returns (uint256);
}
