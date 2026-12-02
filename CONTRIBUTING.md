# Contributing a proposal

This guide describes how we expect a proposal PR to look. It is a general guide, not a complete rule book. When a case is not covered, follow the latest merged proposal of the same type, or ask in the PR.

Each document covers one part of the work:

- [README](./README.md): the governance flow, setup, deployment and proposal creation.
- [Generator Guide](./generator/README.md): how to create the proposal files.
- [Testing Guide](./docs/TESTING_GUIDE.md): how to run the tests and read the diffs.
- [Glossary](./docs/GLOSSARY.md): the terms used in these documents.
- This guide: what a proposal PR must contain before review.
- [PR template](./.github/PULL_REQUEST_TEMPLATE.md): the pre-review checklist.

## Before you ask for a review

1. Rebase on the latest `main`, then run the [setup](./README.md#setup) again.
2. Run `pnpm lint:fix` and commit the result.
3. [Run the tests](./docs/TESTING_GUIDE.md#running-tests) and commit the new reports in `diffs/`.
4. Go through the [PR template](./.github/PULL_REQUEST_TEMPLATE.md) checklist.

## Generator and naming

- Create the proposal with the [generator](./generator/README.md). Keep `config.ts` in the proposal folder as the source of truth. To change an input, edit `config.ts` and [generate again](./generator/README.md#config-file-mode).
- Fix a gap in the generator in its own PR. Until it merges, list each manual change to a generated file in the PR description.
- Choose the `shortName` once. Write it in PascalCase, with acronyms in uppercase (`GHO`, `GSM`, `CCIP`, `EMode`). Do not rename generated files by hand.
- Use token symbols exactly as the address book writes them.

## Payload

- Check every value against the latest forum post, the risk provider's post and the Snapshot vote. If they disagree, ask the proposal author before you write code.
- Read the live state first. Change only what the proposal changes, use `EngineFlags.KEEP_CURRENT` for the rest, and remove updates that change nothing.
- Prefer the [config engine](./README.md#config-engine-aave-v3-origin) and existing helpers to raw calls. Keep `execute()` short and easy to read.
- A payload holds no storage, because it runs through `delegatecall`. Contracts that the payload needs are deployed and verified before the AIP.
- If a value is missing from the address book, add it there first. Give repeated values a named constant.
- Take token amounts from live balances, and allow for rounding and interest that accrues before execution.

## Interfaces

Put interfaces in `src/interfaces`, never inline in a payload or test. Reuse an interface from the address book, aave-helpers or aave-v3-origin when one exists.

Every interface has a NatSpec header with `@title`, `@notice` and a source line:

```solidity
/**
 * @title IGsm
 * @author Aave Labs
 * @notice Interface of the Gsm contract
 * @dev Copied from https://github.com/aave/gho-core/blob/<commit>/src/contracts/facilitators/gsm/interfaces/IGsm.sol
 */
```

- `@dev Copied from <permalink>`: the declarations match upstream. Only imports, pragma or formatting differ.
- `@dev Adapted from <permalink>`: a subset, a superset, a rename, or an interface pulled out of a contract.
- `@dev Written for this repository; no upstream interface.`: no upstream source exists.
- Pin the permalink to a commit, not a branch. Add `@author` only where upstream has one.
- Keep the upstream name and spelling, for example `IGhoToken`. Check new declarations against the deployed contract.

## Tests

- Keep the [default test suite](./docs/TESTING_GUIDE.md#default-test-suite) on every network that the payload touches.
- Assert the state before and after `executePayload`. A test must fail if you remove a line of the payload.
- Take expected values from an independent source, such as the address book, an on-chain read or a hand-computed value. Never from the payload under test.
- Test the user flow that the proposal enables, for example a supply and borrow in a new eMode.
- Use the same [fork block](./docs/TESTING_GUIDE.md#selecting-fork-block) in `config.ts` and the tests.

## AIP text

- The [AIP text](./README.md#2-create-an-aip) describes what the payload does, and its numbers, addresses and networks match the payload. If the payload differs from the forum post, say so.
- Use the template sections: Simple Summary, Motivation, Specification, References, Copyright.
- Use the same title, author and links in the front matter, `config.ts` and the payload NatSpec.
- Link addresses to the block explorer of their chain, and link external code at a commit.
- Use one term and one number format for each concept in the whole text.

## PR description

- Say what each payload does and, if there is more than one, the execution order.
- Give evidence for external dependencies and the test command with its result.
- Keep the PR as a draft until the AIP text is ready. Merge dependency PRs, such as address book or aave-helpers changes, first.
