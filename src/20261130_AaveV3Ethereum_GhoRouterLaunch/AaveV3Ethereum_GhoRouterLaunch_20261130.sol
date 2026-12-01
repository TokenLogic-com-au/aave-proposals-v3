// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.0;

import {AaveV3EthereumAssets} from 'aave-address-book/AaveV3Ethereum.sol';
import {GhoEthereum} from 'aave-address-book/GhoEthereum.sol';
import {IProposalGenericExecutor} from 'aave-helpers/src/interfaces/IProposalGenericExecutor.sol';

import {IGhoRouter} from '../interfaces/IGhoRouter.sol';

/**
 * @title GhoRouter Launch
 * @author TokenLogic
 * - Snapshot: https://snapshot.box/#/s:aavedao.eth/proposal/0xb9e9b01efcf6151bade78546d0f51f11d7961939b649fb7717e82ea3d43d4f47
 * - Discussion: https://governance.aave.com/t/arfc-sgho-launch-configuration/24346
 */
contract AaveV3Ethereum_GhoRouterLaunch_20261130 is IProposalGenericExecutor {
  // TODO: replace with the deployed GhoRouter (owner: EXECUTOR_LVL_1, guardian: PROTOCOL_GUARDIAN).
  // Placeholder is the sGHO address until deployment.
  address public constant GHO_ROUTER = 0xE1753F2e00940cC31213dd92013cF019DFE4ca1d;

  function execute() external {
    IGhoRouter(GHO_ROUTER).allowGsm(GhoEthereum.GSM_USDC);
    IGhoRouter(GHO_ROUTER).allowGsm(GhoEthereum.GSM_USDT);

    IGhoRouter(GHO_ROUTER).setTokenToStata(
      AaveV3EthereumAssets.USDC_UNDERLYING,
      AaveV3EthereumAssets.USDC_STATA_TOKEN
    );
    IGhoRouter(GHO_ROUTER).setTokenToStata(
      AaveV3EthereumAssets.USDT_UNDERLYING,
      AaveV3EthereumAssets.USDT_STATA_TOKEN
    );
  }
}
