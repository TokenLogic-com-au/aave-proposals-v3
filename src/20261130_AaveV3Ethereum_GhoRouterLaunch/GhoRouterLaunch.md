---
title: "GhoRouter Launch"
author: "TokenLogic"
discussions: "https://governance.aave.com/t/arfc-sgho-launch-configuration/24346"
snapshot: "https://snapshot.box/#/s:aavedao.eth/proposal/0xb9e9b01efcf6151bade78546d0f51f11d7961939b649fb7717e82ea3d43d4f47"
---

## Simple Summary

This proposal activates the GhoRouter on Ethereum, as approved in the [ARFC] sGHO Launch Configuration. The GhoRouter lets users and integrators move between USDC, USDT, their static aTokens, GHO and sGHO in a single transaction, routing through the existing GSMs and the sGHO vault.

## Motivation

As an example, without the router, converting USDC to sGHO takes three separate operations: deposit USDC into stataUSDC, sell stataUSDC on the GSM for GHO, then deposit GHO into sGHO. The GhoRouter performs the full flow atomically, in both directions.

This removes conversion friction for new depositors and gives centralised exchanges and DeFi protocols a single integration point for one-click sGHO entry and exit.

## Specification

The GhoRouter has been deployed at [`TODO`](https://etherscan.io/address/TODO) with the following two addresses and permissions:

| Role     | Holder                                                              | Permissions                                                                                                               |
| -------- | ------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| Owner    | Governance Level 1 Executor                                         | Allow and revoke GSMs, manage the underlying to static aToken mapping, pause, unpause, rescue tokens, update the guardian |
| Guardian | Aave Protocol Guardian `0x2CFe3ec4d5a6811f4B8067F0DE7e47DfA938Aa30` | Pause, update the guardian                                                                                                |

Governance owns the router, and the guardian matches the sGHO `PAUSE_GUARDIAN_ROLE` holder set in the sGHO Launch AIP.

Once configured, the router supports the following routes:

| Input                    | Output                   | Path                                         |
| ------------------------ | ------------------------ | -------------------------------------------- |
| GHO                      | sGHO                     | sGHO deposit                                 |
| sGHO                     | GHO                      | sGHO redeem                                  |
| USDC, USDT or stataToken | GHO                      | GSM sell (wrapping the underlying if needed) |
| USDC, USDT or stataToken | sGHO                     | GSM sell, then sGHO deposit                  |
| GHO                      | USDC, USDT or stataToken | GSM buy (unwrapping if needed)               |
| sGHO                     | USDC, USDT or stataToken | sGHO redeem, then GSM buy                    |

The functions needed for this set up are listed below:

| Action            | Parameters                                                                                                                                                             |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `allowGsm`        | [GSM USDC](https://etherscan.io/address/0x3A3868898305f04beC7FEa77BecFf04C13444112) (settles in waEthUSDC)                                                             |
| `allowGsm`        | [GSM USDT](https://etherscan.io/address/0x882285E62656b9623AF136Ce3078c6BdCc33F5E3) (settles in waEthUSDT)                                                             |
| `setTokenToStata` | [USDC](https://etherscan.io/address/0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48) → [waEthUSDC](https://etherscan.io/address/0xD4fa2D31b7968E448877f69A96DE69f5de8cD23E) |
| `setTokenToStata` | [USDT](https://etherscan.io/address/0xdAC17F958D2ee523a2206206994597C13D831ec7) → [waEthUSDT](https://etherscan.io/address/0x7Bc3485026Ac48b6cf9BaF0A377477Fff5703Af8) |

### Security

Every swap enforces a minimum output and a deadline. The router never holds funds between transactions: any input the GSM does not use is returned to the caller.

The GhoRouter was reviewed by ChainSecurity at commit `0082416`. The report is linked in the references below.

## References

- Implementation: [AaveV3Ethereum](https://github.com/aave-dao/aave-proposals-v3/blob/main/src/20261130_AaveV3Ethereum_GhoRouterLaunch/AaveV3Ethereum_GhoRouterLaunch_20261130.sol)
- Tests: [AaveV3Ethereum](https://github.com/aave-dao/aave-proposals-v3/blob/main/src/20261130_AaveV3Ethereum_GhoRouterLaunch/AaveV3Ethereum_GhoRouterLaunch_20261130.t.sol)
- GhoRouter: [aave-dao/gho-origin#50](https://github.com/aave-dao/gho-origin/pull/50) (supersedes #34, which the ARFC links)
- Audit: [ChainSecurity](https://github.com/aave-dao/gho-origin/blob/main/audits/2026-11-27_GhoRouter_ChainSecurity.pdf)
- [Snapshot](https://snapshot.box/#/s:aavedao.eth/proposal/0xb9e9b01efcf6151bade78546d0f51f11d7961939b649fb7717e82ea3d43d4f47)
- [Discussion](https://governance.aave.com/t/arfc-sgho-launch-configuration/24346)

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
