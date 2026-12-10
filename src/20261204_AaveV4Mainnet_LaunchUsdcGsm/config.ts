import {ConfigFile} from '../../generator/types';
export const config: ConfigFile = {
  rootOptions: {
    markets: ['AaveV4Ethereum'],
    title: 'Launch USDC GSM on Aave V4',
    shortName: 'LaunchUsdcGsm',
    date: '20261204',
    author: 'TokenLogic',
    discussion: 'TODO',
    snapshot: 'TODO',
    votingNetwork: 'AVALANCHE',
  },
  marketOptions: {
    AaveV4Ethereum: {configs: {OTHERS: {}}, cache: {blockNumber: 26600795}},
  },
};
