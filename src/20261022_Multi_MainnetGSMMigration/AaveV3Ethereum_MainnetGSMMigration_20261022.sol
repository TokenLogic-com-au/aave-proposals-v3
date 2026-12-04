// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {GhoEthereum} from 'aave-address-book/GhoEthereum.sol';
import {GovernanceV3Ethereum} from 'aave-address-book/GovernanceV3Ethereum.sol';
import {IProposalGenericExecutor} from 'aave-helpers/src/interfaces/IProposalGenericExecutor.sol';

import {IGsm} from 'src/interfaces/IGsm.sol';
import {IGsmRegistry} from 'src/interfaces/IGsmRegistry.sol';
import {IGhoReserve} from 'src/interfaces/IGhoReserve.sol';

/**
 * @title Mainnet GSM migration
 * @author TokenLogic
 * - Snapshot: TODO
 * - Discussion: TODO
 */
contract AaveV3Ethereum_MainnetGSMMigration_20261022 is IProposalGenericExecutor {
  // Gsm4626 over AaveV4EthereumTokenizationSpokes.CORE_USDC_TOKENIZATION_SPOKE
  // https://etherscan.io/address/0x382b8431B4b141A7420F0E01229B005309246fEe
  address public constant NEW_GSM_USDC = 0x382b8431B4b141A7420F0E01229B005309246fEe;

  // ChainlinkOracleSwapFreezer of NEW_GSM_USDC
  // https://etherscan.io/address/0x20621b503918Fc293ddaeb1A7CcDB93881939289
  address public constant NEW_USDC_ORACLE_SWAP_FREEZER = 0x20621b503918Fc293ddaeb1A7CcDB93881939289;

  // TODO: re-check caps and limits with the risk providers before going live
  uint128 public constant EXPOSURE_CAP_GSM_USDC = 90_000_000e6; // 6 decimals
  uint128 public constant RESERVE_LIMIT_GSM_USDC = 100_000_000e18; // GHO, 18 decimals

  bytes32 public immutable SWAP_FREEZER_ROLE = IGsm(GhoEthereum.GSM_USDC).SWAP_FREEZER_ROLE();
  bytes32 public immutable CONFIGURATOR_ROLE = IGsm(GhoEthereum.GSM_USDC).CONFIGURATOR_ROLE();

  function execute() external {
    _grantAccess();
    _updateFeeStrategy();
  }

  function _grantAccess() internal {
    IGhoReserve(GhoEthereum.GHO_RESERVE).addEntity(NEW_GSM_USDC);

    IGhoReserve(GhoEthereum.GHO_RESERVE).setLimit(NEW_GSM_USDC, RESERVE_LIMIT_GSM_USDC);

    IGsm(NEW_GSM_USDC).updateExposureCap(EXPOSURE_CAP_GSM_USDC);

    IGsm(NEW_GSM_USDC).grantRole(SWAP_FREEZER_ROLE, NEW_USDC_ORACLE_SWAP_FREEZER);
    IGsm(NEW_GSM_USDC).grantRole(SWAP_FREEZER_ROLE, GovernanceV3Ethereum.EXECUTOR_LVL_1);

    IGsmRegistry(GhoEthereum.GSM_REGISTRY).addGsm(NEW_GSM_USDC);

    IGsm(NEW_GSM_USDC).grantRole(CONFIGURATOR_ROLE, GhoEthereum.GHO_GSM_STEWARD);
  }

  function _updateFeeStrategy() internal {
    IGsm(NEW_GSM_USDC).updateFeeStrategy(IGsm(GhoEthereum.GSM_USDC).getFeeStrategy());
  }
}
