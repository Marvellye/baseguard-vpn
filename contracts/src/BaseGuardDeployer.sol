// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "./BaseGuardRegistry.sol";
import "./BaseGuardPayment.sol";

/**
 * @title BaseGuardDeployer
 * @notice Single-tx deployer — deploy this contract and the constructor
 *         deploys both Registry and Payment, emitting the addresses.
 *
 * Usage (from forge or cast):
 *   forge create src/BaseGuardDeployer.sol:BaseGuardDeployer \
 *     --constructor-args <USDC_ADDRESS> \
 *     --rpc-url https://sepolia.base.org \
 *     --private-key $PRIVATE_KEY
 *
 *  Or via cast:
 *   cast send --create $(cat out/BaseGuardDeployer.json | ...) <USDC_ADDRESS>
 */
contract BaseGuardDeployer {

    BaseGuardRegistry public registry;
    BaseGuardPayment  public payment;

    // Base Sepolia USDC
    address public constant USDC_SEPOLIA = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
    // Base Mainnet USDC
    address public constant USDC_MAINNET = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;

    event Deployed(address registry, address payment, address usdc, uint256 chainId);

    constructor(address usdc) {
        registry = new BaseGuardRegistry();
        payment  = new BaseGuardPayment(
            usdc,
            10_000,              // 0.010000 USDC per quota
            10 * 1024 * 1024     // 10 MB per quota
        );

        // Transfer ownership of both contracts to the deployer
        registry.transferOwnership(msg.sender);
        payment.transferOwnership(msg.sender);

        emit Deployed(address(registry), address(payment), usdc, block.chainid);
    }
}
