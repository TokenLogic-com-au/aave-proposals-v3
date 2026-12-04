// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {IERC20} from 'openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';
import {IERC4626} from 'openzeppelin-contracts/contracts/interfaces/IERC4626.sol';
import {SafeERC20} from 'openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol';
import {IPriceOracleGetter} from 'aave-v3-origin/contracts/interfaces/IPriceOracleGetter.sol';
import {AaveV3Ethereum, AaveV3EthereumAssets} from 'aave-address-book/AaveV3Ethereum.sol';
import {AaveV4EthereumAssets, AaveV4EthereumHubs, AaveV4EthereumTokenizationSpokes} from 'aave-address-book/AaveV4Ethereum.sol';
import {GovernanceV3Ethereum} from 'aave-address-book/GovernanceV3Ethereum.sol';
import {GhoEthereum} from 'aave-address-book/GhoEthereum.sol';
import {ProtocolV4TestBaseEthereum} from 'aave-helpers/src/v4-protocol-test/ProtocolV4TestBaseEthereum.sol';
import {IHub} from 'aave-v4/hub/interfaces/IHub.sol';
import {IFixedPriceStrategy4626} from 'src/interfaces/IFixedPriceStrategy4626.sol';
import {IGhoReserve} from 'src/interfaces/IGhoReserve.sol';
import {IGhoToken} from 'src/interfaces/IGhoToken.sol';
import {IGsm} from 'src/interfaces/IGsm.sol';
import {IGsmFeeStrategy} from 'src/interfaces/IGsmFeeStrategy.sol';
import {IGsmRegistry} from 'src/interfaces/IGsmRegistry.sol';
import {IGsmSteward} from 'src/interfaces/IGsmSteward.sol';
import {IOracleSwapFreezer} from 'src/interfaces/IOracleSwapFreezer.sol';

import {AaveV4Ethereum_LaunchUsdcGsm_20261204} from './AaveV4Ethereum_LaunchUsdcGsm_20261204.sol';

/**
 * @dev Test for AaveV4Ethereum_LaunchUsdcGsm_20261204
 * command: FOUNDRY_PROFILE=test forge test --match-path=src/20261204_AaveV4Mainnet_LaunchUsdcGsm/AaveV4Ethereum_LaunchUsdcGsm_20261204.t.sol -vv
 */
contract AaveV4Ethereum_LaunchUsdcGsm_20261204_Test is ProtocolV4TestBaseEthereum {
  using SafeERC20 for IERC20;

  struct GsmConfig {
    uint256 sellFee;
    uint256 buyFee;
    uint256 exposureCap;
    uint256 reserveLimit;
    bool freezerCanUnfreeze;
    uint256 freezeLowerBound;
    uint256 freezeUpperBound;
    uint256 unfreezeLowerBound;
    uint256 unfreezeUpperBound;
  }

  AaveV4Ethereum_LaunchUsdcGsm_20261204 internal proposal;

  IGhoReserve internal constant GHO_RESERVE = IGhoReserve(GhoEthereum.GHO_RESERVE);
  IERC20 internal constant GHO = IERC20(GhoEthereum.GHO_TOKEN);
  address internal constant COLLECTOR = address(AaveV3Ethereum.COLLECTOR);
  address internal constant EXECUTOR = GovernanceV3Ethereum.EXECUTOR_LVL_1;
  address internal constant WA_CORE_USDC =
    address(AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE);
  IHub internal constant CORE_HUB = IHub(address(AaveV4EthereumHubs.CORE_HUB));

  function setUp() public {
    vm.createSelectFork(vm.rpcUrl('mainnet'), 26494707);
    proposal = new AaveV4Ethereum_LaunchUsdcGsm_20261204();
  }

  /**
   * @dev executes the generic test suite including e2e and config snapshots
   * forge-config: default.isolate = true
   */
  function test_defaultProposalExecution() public {
    defaultTest('AaveV4Ethereum_LaunchUsdcGsm_20261204', address(proposal));
  }

  /// --- Hub spoke config update ---

  function test_coreUsdcTokenizationSpokeAddCap() public {
    uint256 assetId = CORE_HUB.getAssetId(AaveV4EthereumAssets.USDC_UNDERLYING);
    IHub.SpokeConfig memory configBefore = CORE_HUB.getSpokeConfig(assetId, WA_CORE_USDC);
    uint256 newAddCap = proposal.CORE_USDC_TOKENIZATION_SPOKE_ADD_CAP();
    assertLt(uint256(configBefore.addCap), newAddCap, 'add cap not lower before');

    executePayload(vm, address(proposal));

    IHub.SpokeConfig memory configAfter = CORE_HUB.getSpokeConfig(assetId, WA_CORE_USDC);
    assertEq(uint256(configAfter.addCap), newAddCap, 'wrong add cap');
    assertEq(configAfter.drawCap, configBefore.drawCap, 'draw cap changed');
    assertEq(
      configAfter.riskPremiumThreshold,
      configBefore.riskPremiumThreshold,
      'risk premium threshold changed'
    );
    assertEq(configAfter.active, configBefore.active, 'active flag changed');
    assertEq(configAfter.halted, configBefore.halted, 'halted flag changed');
  }

  function test_depositAboveOldAddCap_USDC() public {
    uint256 assetId = CORE_HUB.getAssetId(AaveV4EthereumAssets.USDC_UNDERLYING);
    uint256 oldAddCapAmount = uint256(CORE_HUB.getSpokeConfig(assetId, WA_CORE_USDC).addCap) *
      10 ** IERC4626(WA_CORE_USDC).decimals();
    // Deposit above the old add cap, regardless of what the spoke already holds
    uint256 amount = oldAddCapAmount + IERC4626(WA_CORE_USDC).totalAssets();
    assertLt(IERC4626(WA_CORE_USDC).maxDeposit(address(this)), amount, 'deposit fits before');

    executePayload(vm, address(proposal));

    assertGe(
      IERC4626(WA_CORE_USDC).maxDeposit(address(this)),
      amount,
      'deposit does not fit after'
    );
    deal(AaveV4EthereumAssets.USDC_UNDERLYING, address(this), amount);
    IERC20(AaveV4EthereumAssets.USDC_UNDERLYING).forceApprove(WA_CORE_USDC, amount);
    uint256 expectedShares = IERC4626(WA_CORE_USDC).previewDeposit(amount);
    uint256 shares = IERC4626(WA_CORE_USDC).deposit(amount, address(this));
    assertEq(shares, expectedShares, 'wrong shares minted');
    assertEq(IERC20(WA_CORE_USDC).balanceOf(address(this)), shares, 'shares not received');
  }

  /// --- Grant access to new GSM ---

  function test_newGsmRegisteredInGhoReserve() public {
    assertFalse(GHO_RESERVE.isEntity(proposal.NEW_GSM_USDC()), 'USDC GSM entity before');
    uint256 totalEntitiesBefore = GHO_RESERVE.totalEntities();

    executePayload(vm, address(proposal));

    assertTrue(GHO_RESERVE.isEntity(proposal.NEW_GSM_USDC()), 'USDC GSM not an entity');
    assertEq(GHO_RESERVE.totalEntities(), totalEntitiesBefore + 1, 'wrong total entities');
    assertEq(
      GHO_RESERVE.getLimit(proposal.NEW_GSM_USDC()),
      proposal.RESERVE_LIMIT_GSM_USDC(),
      'wrong USDC GSM limit'
    );
  }

  function test_newGsmInRegistry() public {
    assertFalse(_isInRegistry(proposal.NEW_GSM_USDC()), 'USDC GSM in registry before');
    IGsmRegistry registry = IGsmRegistry(GhoEthereum.GSM_REGISTRY);
    uint256 lengthBefore = registry.getGsmListLength();

    executePayload(vm, address(proposal));

    assertTrue(_isInRegistry(proposal.NEW_GSM_USDC()), 'USDC GSM not in registry');
    assertEq(registry.getGsmListLength(), lengthBefore + 1, 'wrong registry length');
  }

  function test_newGsmRoles_USDC() public {
    _assertNewGsmRoles(IGsm(proposal.NEW_GSM_USDC()), proposal.NEW_USDC_ORACLE_SWAP_FREEZER());
  }

  function test_newGsmConfig_USDC() public {
    executePayload(vm, address(proposal));

    _checkGsmConfig(
      IGsm(proposal.NEW_GSM_USDC()),
      WA_CORE_USDC,
      IOracleSwapFreezer(proposal.NEW_USDC_ORACLE_SWAP_FREEZER()),
      GsmConfig({
        sellFee: 0, // 0.00%
        buyFee: 0.0015e4, // 0.15%
        exposureCap: proposal.EXPOSURE_CAP_GSM_USDC(),
        reserveLimit: proposal.RESERVE_LIMIT_GSM_USDC(),
        freezerCanUnfreeze: true,
        freezeLowerBound: 0.99e8,
        freezeUpperBound: 1.01e8,
        unfreezeLowerBound: 0.995e8,
        unfreezeUpperBound: 1.005e8
      })
    );
  }

  /// --- New GSM underlying ---

  function test_newGsmUnderlyingIsCoreUsdcTokenizationSpoke() public view {
    assertEq(
      IGsm(proposal.NEW_GSM_USDC()).UNDERLYING_ASSET(),
      address(AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE),
      'GSM underlying is not the Core USDC TokenizationSpoke'
    );
  }

  function test_coreUsdcTokenizationSpokeAssetIsUsdc() public view {
    assertEq(
      AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE.asset(),
      AaveV4EthereumAssets.USDC_UNDERLYING,
      'spoke asset is not USDC'
    );
  }

  function test_coreUsdcTokenizationSpokeHubIsCoreHub() public view {
    assertEq(
      AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE.hub(),
      address(AaveV4EthereumHubs.CORE_HUB),
      'spoke hub is not the Core Hub'
    );
    assertEq(
      AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE.assetId(),
      AaveV4EthereumHubs.CORE_HUB.getAssetId(AaveV4EthereumAssets.USDC_UNDERLYING),
      'spoke asset id is not USDC on the Core Hub'
    );
  }

  /// --- Update fee strategies ---

  function test_newGsmReusesOldFeeStrategy() public {
    address usdcFeeStrategy = IGsm(GhoEthereum.GSM_USDC).getFeeStrategy();
    assertEq(IGsm(proposal.NEW_GSM_USDC()).getFeeStrategy(), address(0), 'USDC fee set before');

    executePayload(vm, address(proposal));

    assertEq(
      IGsm(proposal.NEW_GSM_USDC()).getFeeStrategy(),
      usdcFeeStrategy,
      'wrong USDC fee strategy'
    );
  }

  function test_ghoSupplyAndReserveUnchanged() public {
    uint256 ghoSupplyBefore = GHO.totalSupply();
    uint256 reserveBalanceBefore = GHO.balanceOf(address(GHO_RESERVE));

    executePayload(vm, address(proposal));

    assertEq(GHO.totalSupply(), ghoSupplyBefore, 'GHO supply changed');
    assertEq(GHO.balanceOf(address(GHO_RESERVE)), reserveBalanceBefore, 'GhoReserve GHO changed');
  }

  /// --- New OracleSwapFreezer ---

  function test_oracleSwapFreezers_USDC() public {
    _assertOracleSwapFreezer(
      IGsm(proposal.NEW_GSM_USDC()),
      IOracleSwapFreezer(proposal.NEW_USDC_ORACLE_SWAP_FREEZER()),
      AaveV3EthereumAssets.USDC_UNDERLYING
    );
  }

  /// --- Existing GSMs untouched ---

  function test_oldGsmUntouched_USDC() public {
    _assertOldGsmUntouched(IGsm(GhoEthereum.GSM_USDC), AaveV3EthereumAssets.USDC_STATA_TOKEN);
  }

  function test_oldGsmUntouched_USDT() public {
    _assertOldGsmUntouched(IGsm(GhoEthereum.GSM_USDT), AaveV3EthereumAssets.USDT_STATA_TOKEN);
  }

  function test_oldGsmRolesKept_USDC() public {
    _assertOldGsmRolesKept(IGsm(GhoEthereum.GSM_USDC), GhoEthereum.GSM_USDC_ORACLE_SWAP_FREEZER);
  }

  function test_oldGsmRolesKept_USDT() public {
    _assertOldGsmRolesKept(IGsm(GhoEthereum.GSM_USDT), GhoEthereum.GSM_USDT_ORACLE_SWAP_FREEZER);
  }

  /// --- Post-execution behaviour ---

  function test_oldGsmBothLanesOpen_USDC() public {
    _assertGsmOperational(
      IGsm(GhoEthereum.GSM_USDC),
      AaveV3EthereumAssets.USDC_UNDERLYING,
      100_000e6
    );
  }

  function test_newGsmOperational_USDC() public {
    _assertGsmOperational(
      IGsm(proposal.NEW_GSM_USDC()),
      AaveV4EthereumAssets.USDC_UNDERLYING,
      100_000e6
    );
  }

  function test_ghoGsmStewardCanUpdateExposureCap_USDC() public {
    _assertStewardCanUpdateExposureCap(IGsm(proposal.NEW_GSM_USDC()));
  }

  function test_ghoGsmStewardCanUpdateFees_USDC() public {
    _assertStewardCanUpdateFees(IGsm(proposal.NEW_GSM_USDC()));
  }

  /// --- Helpers ---

  function _assertNewGsmRoles(IGsm gsm, address freezer) internal {
    assertFalse(gsm.hasRole(gsm.SWAP_FREEZER_ROLE(), freezer), 'freezer role before');
    assertFalse(gsm.hasRole(gsm.SWAP_FREEZER_ROLE(), EXECUTOR), 'executor freezer role before');
    assertFalse(
      gsm.hasRole(gsm.CONFIGURATOR_ROLE(), GhoEthereum.GHO_GSM_STEWARD),
      'steward role before'
    );

    executePayload(vm, address(proposal));

    assertTrue(gsm.hasRole(bytes32(0), EXECUTOR), 'executor is not admin');
    assertTrue(gsm.hasRole(gsm.CONFIGURATOR_ROLE(), EXECUTOR), 'executor is not configurator');
    assertTrue(gsm.hasRole(gsm.SWAP_FREEZER_ROLE(), EXECUTOR), 'executor is not swap freezer');
    assertTrue(gsm.hasRole(gsm.SWAP_FREEZER_ROLE(), freezer), 'freezer is not swap freezer');
    assertTrue(
      gsm.hasRole(gsm.CONFIGURATOR_ROLE(), GhoEthereum.GHO_GSM_STEWARD),
      'steward is not configurator'
    );
    assertFalse(gsm.hasRole(gsm.LIQUIDATOR_ROLE(), EXECUTOR), 'executor is liquidator');
    assertFalse(gsm.hasRole(gsm.TOKEN_RESCUER_ROLE(), EXECUTOR), 'executor is token rescuer');
  }

  function _checkGsmConfig(
    IGsm gsm,
    address underlying,
    IOracleSwapFreezer freezer,
    GsmConfig memory config
  ) internal view {
    assertEq(gsm.UNDERLYING_ASSET(), underlying, 'wrong underlying asset');
    assertEq(gsm.GHO_TOKEN(), address(GHO), 'wrong GHO token');
    assertEq(gsm.getGhoReserve(), address(GHO_RESERVE), 'wrong GHO reserve');
    assertEq(gsm.getGhoTreasury(), COLLECTOR, 'wrong GHO treasury');
    assertEq(gsm.getExposureCap(), config.exposureCap, 'wrong exposure cap');
    assertEq(GHO_RESERVE.getLimit(address(gsm)), config.reserveLimit, 'wrong reserve limit');
    assertFalse(gsm.getIsFrozen(), 'GSM frozen');
    assertFalse(gsm.getIsSeized(), 'GSM seized');

    IGsmFeeStrategy feeStrategy = IGsmFeeStrategy(gsm.getFeeStrategy());
    assertEq(feeStrategy.getSellFee(1e4), config.sellFee, 'wrong sell fee');
    assertEq(feeStrategy.getBuyFee(1e4), config.buyFee, 'wrong buy fee');

    // Price Strategy: 1:1 against the ERC-4626 share value
    IFixedPriceStrategy4626 priceStrategy = IFixedPriceStrategy4626(gsm.PRICE_STRATEGY());
    assertEq(
      priceStrategy.getAssetPriceInGho(1e6, true),
      IERC4626(underlying).previewMint(1e6) * 1e12,
      'wrong asset price in GHO (round up)'
    );
    assertEq(
      priceStrategy.getAssetPriceInGho(1e6, false),
      IERC4626(underlying).convertToAssets(1e6) * 1e12,
      'wrong asset price in GHO (round down)'
    );
    assertEq(
      priceStrategy.getGhoPriceInAsset(1 ether, true),
      IERC4626(underlying).previewWithdraw(1e6),
      'wrong GHO price in asset (round up)'
    );
    assertEq(
      priceStrategy.getGhoPriceInAsset(1 ether, false),
      IERC4626(underlying).convertToShares(1e6),
      'wrong GHO price in asset (round down)'
    );

    assertEq(freezer.GSM(), address(gsm), 'wrong freezer GSM');
    assertEq(
      freezer.ADDRESS_PROVIDER(),
      address(AaveV3Ethereum.POOL_ADDRESSES_PROVIDER),
      'wrong freezer address provider'
    );
    assertEq(freezer.getCanUnfreeze(), config.freezerCanUnfreeze, 'wrong freezer unfreeze flag');
    (uint256 lowerBound, uint256 upperBound) = freezer.getFreezeBound();
    assertEq(lowerBound, config.freezeLowerBound, 'wrong freeze lower bound');
    assertEq(upperBound, config.freezeUpperBound, 'wrong freeze upper bound');
    (lowerBound, upperBound) = freezer.getUnfreezeBound();
    assertEq(lowerBound, config.unfreezeLowerBound, 'wrong unfreeze lower bound');
    assertEq(upperBound, config.unfreezeUpperBound, 'wrong unfreeze upper bound');
  }

  function _assertOracleSwapFreezer(
    IGsm gsm,
    IOracleSwapFreezer freezer,
    address oracleAsset
  ) internal {
    (uint128 freezeLowerBound, ) = freezer.getFreezeBound();
    (uint128 unfreezeLowerBound, ) = freezer.getUnfreezeBound();
    _mockAssetPrice(oracleAsset, freezeLowerBound - 1);

    (bool canPerformUpkeep, ) = freezer.checkUpkeep('');
    assertFalse(canPerformUpkeep, 'freezer can act before execution');

    executePayload(vm, address(proposal));

    (canPerformUpkeep, ) = freezer.checkUpkeep('');
    assertTrue(canPerformUpkeep, 'freezer cannot freeze on depeg');
    freezer.performUpkeep('');
    assertTrue(gsm.getIsFrozen(), 'GSM not frozen on depeg');

    _mockAssetPrice(oracleAsset, unfreezeLowerBound + 1);
    (canPerformUpkeep, ) = freezer.checkUpkeep('');
    assertTrue(canPerformUpkeep, 'freezer cannot unfreeze on repeg');
    freezer.performUpkeep('');
    assertFalse(gsm.getIsFrozen(), 'GSM not unfrozen on repeg');
  }

  function _assertGsmOperational(IGsm gsm, address asset, uint256 assetAmount) internal {
    executePayload(vm, address(proposal));

    address share = gsm.UNDERLYING_ASSET();
    deal(asset, address(this), assetAmount);
    IERC20(asset).forceApprove(share, assetAmount);
    uint256 shares = IERC4626(share).deposit(assetAmount, address(this));

    uint256 gsmSharesBefore = IERC20(share).balanceOf(address(gsm));
    uint256 usedBefore = GHO_RESERVE.getUsed(address(gsm));

    // Sell: shares in, GHO out at the share value minus the sell fee
    uint256 grossGho = IERC4626(share).previewRedeem(shares) * 1e12;
    uint256 sellFee = IGsmFeeStrategy(gsm.getFeeStrategy()).getSellFee(grossGho);
    IERC20(share).forceApprove(address(gsm), shares);
    (uint256 sharesSold, uint256 ghoBought) = gsm.sellAsset(shares, address(this));
    assertEq(sharesSold, shares, 'not all shares sold');
    assertEq(ghoBought, grossGho - sellFee, 'wrong GHO bought');
    assertEq(GHO.balanceOf(address(this)), ghoBought, 'GHO not received');
    assertEq(IERC20(share).balanceOf(address(gsm)), gsmSharesBefore + shares, 'shares not in GSM');
    assertEq(GHO_RESERVE.getUsed(address(gsm)), usedBefore + grossGho, 'GSM used not increased');

    uint256 sharesToBuy = shares / 2;
    (, uint256 ghoNeeded, , uint256 fee) = gsm.getGhoAmountForBuyAsset(sharesToBuy);
    assertGt(fee, 0, 'no buy fee charged');
    GHO.approve(address(gsm), ghoNeeded);
    (uint256 sharesBought, uint256 ghoSold) = gsm.buyAsset(sharesToBuy, address(this));
    assertEq(sharesBought, sharesToBuy, 'wrong shares bought');
    assertEq(ghoSold, ghoNeeded, 'wrong GHO sold');
    assertEq(IERC20(share).balanceOf(address(this)), sharesToBuy, 'shares not received');
    assertEq(GHO.balanceOf(address(this)), ghoBought - ghoSold, 'GHO not paid');
  }

  function _assertOldGsmUntouched(IGsm gsm, address stataToken) internal {
    uint256 exposureCapBefore = gsm.getExposureCap();
    uint256 exposureBefore = gsm.getAvailableLiquidity();
    uint256 stataBefore = IERC20(stataToken).balanceOf(address(gsm));
    uint256 usedBefore = GHO_RESERVE.getUsed(address(gsm));
    uint256 limitBefore = GHO_RESERVE.getLimit(address(gsm));
    uint256 feesBefore = gsm.getAccruedFees();
    address feeStrategyBefore = gsm.getFeeStrategy();
    assertEq(gsm.UNDERLYING_ASSET(), stataToken, 'unexpected GSM underlying');
    assertGt(exposureBefore, 0, 'GSM empty before');
    assertGt(exposureCapBefore, 0, 'GSM exposure cap zero before');
    assertFalse(gsm.getIsSeized(), 'GSM seized before');
    assertFalse(gsm.getIsFrozen(), 'GSM frozen before');

    executePayload(vm, address(proposal));

    assertFalse(gsm.getIsSeized(), 'GSM seized');
    assertFalse(gsm.getIsFrozen(), 'GSM frozen');
    assertEq(gsm.getExposureCap(), exposureCapBefore, 'GSM exposure cap changed');
    assertEq(gsm.getAvailableLiquidity(), exposureBefore, 'GSM exposure changed');
    assertEq(IERC20(stataToken).balanceOf(address(gsm)), stataBefore, 'stataToken moved');
    assertEq(gsm.getAccruedFees(), feesBefore, 'GSM fees changed');
    assertEq(gsm.getFeeStrategy(), feeStrategyBefore, 'GSM fee strategy changed');
    assertTrue(GHO_RESERVE.isEntity(address(gsm)), 'GSM removed from reserve');
    assertEq(GHO_RESERVE.getUsed(address(gsm)), usedBefore, 'GSM used changed');
    assertEq(GHO_RESERVE.getLimit(address(gsm)), limitBefore, 'GSM limit changed');
    assertTrue(_isInRegistry(address(gsm)), 'GSM removed from registry');
  }

  function _assertOldGsmRolesKept(IGsm gsm, address freezer) internal {
    bytes32 swapFreezerRole = proposal.SWAP_FREEZER_ROLE();
    bytes32 configuratorRole = proposal.CONFIGURATOR_ROLE();

    executePayload(vm, address(proposal));

    assertTrue(gsm.hasRole(bytes32(0), EXECUTOR), 'executor admin revoked');
    assertTrue(gsm.hasRole(swapFreezerRole, freezer), 'freezer role revoked');
    assertTrue(gsm.hasRole(swapFreezerRole, EXECUTOR), 'executor freezer role revoked');
    assertTrue(gsm.hasRole(configuratorRole, GhoEthereum.GHO_GSM_STEWARD), 'steward role revoked');
    assertTrue(gsm.hasRole(configuratorRole, EXECUTOR), 'executor configurator role revoked');
    assertFalse(gsm.hasRole(gsm.LIQUIDATOR_ROLE(), EXECUTOR), 'executor is liquidator');
  }

  function _assertStewardCanUpdateExposureCap(IGsm gsm) internal {
    executePayload(vm, address(proposal));

    uint128 newExposureCap = gsm.getExposureCap() + 1;
    vm.prank(GhoEthereum.RISK_COUNCIL);
    IGsmSteward(GhoEthereum.GHO_GSM_STEWARD).updateGsmExposureCap(address(gsm), newExposureCap);
    assertEq(gsm.getExposureCap(), newExposureCap, 'steward could not update exposure cap');
  }

  function _assertStewardCanUpdateFees(IGsm gsm) internal {
    executePayload(vm, address(proposal));

    IGsmFeeStrategy feeStrategy = IGsmFeeStrategy(gsm.getFeeStrategy());
    uint256 buyFee = feeStrategy.getBuyFee(1e4);
    uint256 sellFee = feeStrategy.getSellFee(1e4);

    vm.prank(GhoEthereum.RISK_COUNCIL);
    IGsmSteward(GhoEthereum.GHO_GSM_STEWARD).updateGsmBuySellFees(
      address(gsm),
      buyFee + 1,
      sellFee
    );
    assertEq(
      IGsmFeeStrategy(gsm.getFeeStrategy()).getBuyFee(1e4),
      buyFee + 1,
      'steward could not update fees'
    );
  }

  function _isInRegistry(address gsm) internal returns (bool) {
    IGsmRegistry registry = IGsmRegistry(GhoEthereum.GSM_REGISTRY);
    uint256 length = registry.getGsmListLength();
    for (uint256 i; i < length; ++i) {
      if (registry.getGsmAtIndex(i) == gsm) return true;
    }
    return false;
  }

  function _mockAssetPrice(address asset, uint256 price) internal {
    vm.mockCall(
      address(AaveV3Ethereum.ORACLE),
      abi.encodeWithSelector(IPriceOracleGetter.getAssetPrice.selector, asset),
      abi.encode(price)
    );
  }
}
