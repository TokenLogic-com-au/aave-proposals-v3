// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.0;

import {IERC20} from 'openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';
import {IERC4626} from 'openzeppelin-contracts/contracts/interfaces/IERC4626.sol';
import {SafeERC20} from 'openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol';
import {Ownable} from 'openzeppelin-contracts/contracts/access/Ownable.sol';
import {Pausable} from 'openzeppelin-contracts/contracts/utils/Pausable.sol';
import {IWithGuardian} from 'solidity-utils/contracts/access-control/interfaces/IWithGuardian.sol';
import {AaveV3Ethereum, AaveV3EthereumAssets} from 'aave-address-book/AaveV3Ethereum.sol';
import {GhoEthereum} from 'aave-address-book/GhoEthereum.sol';
import {GovernanceV3Ethereum} from 'aave-address-book/GovernanceV3Ethereum.sol';
import {MiscEthereum} from 'aave-address-book/MiscEthereum.sol';
import {ProtocolV3TestBase} from 'aave-helpers/src/ProtocolV3TestBase.sol';

import {IGhoRouter} from '../interfaces/IGhoRouter.sol';
import {IGsm} from '../interfaces/IGsm.sol';
import {IGsmFeeStrategy} from '../interfaces/IGsmFeeStrategy.sol';
import {AaveV3Ethereum_GhoRouterLaunch_20261130} from './AaveV3Ethereum_GhoRouterLaunch_20261130.sol';

/**
 * @dev Test for AaveV3Ethereum_GhoRouterLaunch_20261130
 * command: FOUNDRY_PROFILE=test forge test --match-path=src/20261130_AaveV3Ethereum_GhoRouterLaunch/AaveV3Ethereum_GhoRouterLaunch_20261130.t.sol -vv
 */
contract AaveV3Ethereum_GhoRouterLaunch_20261130_Test is ProtocolV3TestBase {
  using SafeERC20 for IERC20;

  AaveV3Ethereum_GhoRouterLaunch_20261130 internal proposal;
  IGhoRouter internal router;

  uint256 internal constant USD_AMOUNT = 100_000e6;
  /// @dev allowance on top of GSM fees for stata and sGHO conversion rounding (1 bp)
  uint256 internal constant ROUNDING_TOLERANCE = 0.0001e18;
  address internal immutable USER = makeAddr('external-user');

  function setUp() public {
    // TODO: bump the fork block past the GhoRouter deployment
    vm.createSelectFork(vm.rpcUrl('mainnet'), 26530194);
    proposal = new AaveV3Ethereum_GhoRouterLaunch_20261130();
    router = IGhoRouter(proposal.GHO_ROUTER());
  }

  /**
   * @dev executes the generic test suite including e2e and config snapshots
   * forge-config: default.isolate = true
   */
  function test_defaultProposalExecution() public {
    defaultTest('AaveV3Ethereum_GhoRouterLaunch_20261130', AaveV3Ethereum.POOL, address(proposal));
  }

  function test_routerDeployment() public view {
    assertEq(Ownable(address(router)).owner(), GovernanceV3Ethereum.EXECUTOR_LVL_1);
    assertEq(IWithGuardian(address(router)).guardian(), MiscEthereum.PROTOCOL_GUARDIAN);
    assertEq(router.GHO(), GhoEthereum.GHO_TOKEN);
    assertEq(router.sGHO(), GhoEthereum.SGHO);
    assertFalse(Pausable(address(router)).paused());
  }

  function test_configuration() public {
    assertFalse(router.allowedGsm(GhoEthereum.GSM_USDC));
    assertFalse(router.allowedGsm(GhoEthereum.GSM_USDT));
    assertEq(router.tokenToStata(AaveV3EthereumAssets.USDC_UNDERLYING), address(0));
    assertEq(router.tokenToStata(AaveV3EthereumAssets.USDT_UNDERLYING), address(0));

    executePayload(vm, address(proposal));

    assertTrue(router.allowedGsm(GhoEthereum.GSM_USDC));
    assertTrue(router.allowedGsm(GhoEthereum.GSM_USDT));
    assertEq(
      router.tokenToStata(AaveV3EthereumAssets.USDC_UNDERLYING),
      AaveV3EthereumAssets.USDC_STATA_TOKEN
    );
    assertEq(
      router.tokenToStata(AaveV3EthereumAssets.USDT_UNDERLYING),
      AaveV3EthereumAssets.USDT_STATA_TOKEN
    );
  }

  function test_gsmRoutesRevertBeforeExecution() public {
    deal(AaveV3EthereumAssets.USDC_UNDERLYING, USER, USD_AMOUNT);

    vm.startPrank(USER);
    IERC20(AaveV3EthereumAssets.USDC_UNDERLYING).forceApprove(address(router), USD_AMOUNT);
    vm.expectRevert(IGhoRouter.GsmNotConfigured.selector);
    router.swap(
      AaveV3EthereumAssets.USDC_UNDERLYING,
      GhoEthereum.SGHO,
      GhoEthereum.GSM_USDC,
      USD_AMOUNT,
      0,
      USER,
      block.timestamp
    );
    vm.stopPrank();
  }

  // Just sanity check tests, all tests live in gho-origin repo
  function test_usdcToSGhoAndBack() public {
    executePayload(vm, address(proposal));
    _roundTrip(
      AaveV3EthereumAssets.USDC_UNDERLYING,
      AaveV3EthereumAssets.USDC_STATA_TOKEN,
      GhoEthereum.GSM_USDC
    );
  }

  // Just sanity check tests, all tests live in gho-origin repo
  function test_usdtToSGhoAndBack() public {
    executePayload(vm, address(proposal));
    _roundTrip(
      AaveV3EthereumAssets.USDT_UNDERLYING,
      AaveV3EthereumAssets.USDT_STATA_TOKEN,
      GhoEthereum.GSM_USDT
    );
  }

  function test_guardianCanPauseOnlyOwnerUnpauses() public {
    vm.prank(MiscEthereum.PROTOCOL_GUARDIAN);
    router.pause();
    assertTrue(Pausable(address(router)).paused());

    deal(AaveV3EthereumAssets.USDC_UNDERLYING, USER, USD_AMOUNT);
    vm.startPrank(USER);
    IERC20(AaveV3EthereumAssets.USDC_UNDERLYING).forceApprove(address(router), USD_AMOUNT);
    vm.expectRevert(Pausable.EnforcedPause.selector);
    router.swap(
      AaveV3EthereumAssets.USDC_UNDERLYING,
      GhoEthereum.SGHO,
      GhoEthereum.GSM_USDC,
      USD_AMOUNT,
      0,
      USER,
      block.timestamp
    );
    vm.stopPrank();

    vm.prank(MiscEthereum.PROTOCOL_GUARDIAN);
    vm.expectRevert(
      abi.encodeWithSelector(
        Ownable.OwnableUnauthorizedAccount.selector,
        MiscEthereum.PROTOCOL_GUARDIAN
      )
    );
    router.unpause();

    vm.prank(GovernanceV3Ethereum.EXECUTOR_LVL_1);
    router.unpause();
    assertFalse(Pausable(address(router)).paused());
  }

  function _roundTrip(address token, address stata, address gsm) internal {
    deal(token, USER, USD_AMOUNT);

    // unused GSM input is refunded to the caller as stata
    uint256 stataIn = IERC4626(stata).previewDeposit(USD_AMOUNT);
    (uint256 stataSold, , , ) = IGsm(gsm).getGhoAmountForSellAsset(stataIn);

    vm.startPrank(USER);
    IERC20(token).forceApprove(address(router), USD_AMOUNT);
    uint256 expectedShares = router.previewSwap(token, GhoEthereum.SGHO, gsm, USD_AMOUNT);
    uint256 shares = router.swap(
      token,
      GhoEthereum.SGHO,
      gsm,
      USD_AMOUNT,
      expectedShares,
      USER,
      block.timestamp
    );
    assertEq(shares, expectedShares);
    assertEq(IERC20(GhoEthereum.SGHO).balanceOf(USER), shares);
    assertEq(IERC20(token).balanceOf(USER), 0);
    assertEq(IERC20(stata).balanceOf(USER), stataIn - stataSold);

    // unused GHO from the sGHO redemption is refunded to the caller
    uint256 ghoRedeemed = IERC4626(GhoEthereum.SGHO).previewRedeem(shares);
    (, uint256 ghoUsed, , ) = IGsm(gsm).getAssetAmountForBuyAsset(ghoRedeemed);

    IERC20(GhoEthereum.SGHO).forceApprove(address(router), shares);
    uint256 expectedOut = router.previewSwap(GhoEthereum.SGHO, token, gsm, shares);
    uint256 out = router.swap(
      GhoEthereum.SGHO,
      token,
      gsm,
      shares,
      expectedOut,
      USER,
      block.timestamp
    );
    vm.stopPrank();

    assertEq(out, expectedOut);
    assertEq(IERC20(token).balanceOf(USER), out);
    assertEq(IERC20(GhoEthereum.SGHO).balanceOf(USER), 0);
    assertEq(IERC20(GhoEthereum.GHO_TOKEN).balanceOf(USER), ghoRedeemed - ghoUsed);

    // round trip only loses GSM sell and buy fees plus rounding
    IGsmFeeStrategy feeStrategy = IGsmFeeStrategy(IGsm(gsm).getFeeStrategy());
    uint256 maxLoss = feeStrategy.getSellFee(1e18) +
      feeStrategy.getBuyFee(1e18) +
      ROUNDING_TOLERANCE;
    assertLe(out, USD_AMOUNT);
    assertApproxEqRel(out, USD_AMOUNT, maxLoss);

    address r = address(router);
    assertEq(IERC20(token).balanceOf(r), 0);
    assertEq(IERC20(stata).balanceOf(r), 0);
    assertEq(IERC20(GhoEthereum.GHO_TOKEN).balanceOf(r), 0);
    assertEq(IERC20(GhoEthereum.SGHO).balanceOf(r), 0);
  }
}
