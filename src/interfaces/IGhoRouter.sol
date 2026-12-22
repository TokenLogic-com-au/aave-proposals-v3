// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title IGhoRouter
 * @notice Interface for GhoRouter contract
 */
interface IGhoRouter {
  /// @dev The GSM is not allowed for swaps
  error GsmNotConfigured();

  /**
   * @notice Swap tokenIn for tokenOut and send output to recipient
   * @dev In GHO <-> sGHO paths, GSM is ignored
   * @dev Reverts while the router is paused
   * @param tokenIn Input token to swap from
   * @param tokenOut Output token address to swap to
   * @param gsm Address of the GSM used to perform swap
   * @param exactAmountIn Amount of tokens to swap. On GHO -> token paths, the maximum GHO to spend;
   * only the GHO the GSM uses is pulled
   * @param minAmountOut Minimum amount of output token to receive (slippage protection)
   * @param recipient Address that receives output token
   * @param deadline Maximum timestamp at which the swap can be executed
   * @return Amount of output token received
   */
  function swap(
    address tokenIn,
    address tokenOut,
    address gsm,
    uint256 exactAmountIn,
    uint256 minAmountOut,
    address recipient,
    uint256 deadline
  ) external returns (uint256);

  /**
   * @notice Allows a GSM to be used for swaps
   * @param gsm GSM address to allow
   */
  function allowGsm(address gsm) external;

  /**
   * @notice Maps an underlying token to its static aToken (stata) so the router can route
   *         swaps that wrap/unwrap through a stata GSM.
   * @param token Underlying token address
   * @param stata Static aToken (ERC4626) that wraps `token`
   */
  function setTokenToStata(address token, address stata) external;

  /**
   * @notice Pauses the router, blocking `swap` and `previewSwap`
   * @dev Only callable by the owner or the guardian
   */
  function pause() external;

  /**
   * @notice Unpauses the router, re-enabling `swap` and `previewSwap`
   * @dev Only callable by the owner
   */
  function unpause() external;

  /**
   * @notice Returns address of the GHO token on the deployed network
   */
  function GHO() external view returns (address);

  /**
   * @notice Returns address of the sGHO vault on the deployed network
   */
  function sGHO() external view returns (address);

  /**
   * @notice Returns whether a GSM is allowed to be used for swaps.
   * @param gsm Address of the GSM to check
   */
  function allowedGsm(address gsm) external view returns (bool);

  /**
   * @notice Returns address of corresponding stataToken for an underlying token.
   * @param token Address of the token to check
   */
  function tokenToStata(address token) external view returns (address);

  /**
   * @notice Preview the amount of tokens received for a given input amount
   * @param tokenIn Input token address
   * @param tokenOut Output token address
   * @param gsm Address of the GSM used to perform swap
   * @param exactAmountIn Amount of input token to sell
   * @return Expected amount of tokenOut from swap
   */
  function previewSwap(
    address tokenIn,
    address tokenOut,
    address gsm,
    uint256 exactAmountIn
  ) external view returns (uint256);
}
