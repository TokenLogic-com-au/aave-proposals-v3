import {ConfigFile} from '../../generator/types';
export const config: ConfigFile = {
  rootOptions: {
    markets: ['AaveV4Ethereum'],
    title: 'Launch USDC GSM on Aave V4',
    shortName: 'LaunchUsdcGsm',
    date: '20261204',
    author: 'TokenLogic',
    discussion:
      'https://governance.aave.com/t/arfc-launch-usdc-gsm-on-aave-v4-ethereum-core-hub/26735',
    snapshot: 'TODO',
    votingNetwork: 'AVALANCHE',
  },
  marketOptions: {
    AaveV4Ethereum: {configs: {OTHERS: {}}, cache: {blockNumber: 26600795}},
  },
};
