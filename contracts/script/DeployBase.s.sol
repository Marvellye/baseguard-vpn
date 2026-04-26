// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "../src/BaseGuardRegistry.sol";
import "../src/BaseGuardPayment.sol";

/**
 * @notice deploy via:
 *
 * forge create script/DeployBase.s.sol:DeployBase \
 *   --constructor-args <USDC_ADDRESS> \
 *   --rpc-url https://sepolia.base.org \
 *   --private-key $PRIVATE_KEY
 *
 * Or deploy BaseGuardDeployer.sol instead (single-tx, recommended).
 */
contract DeployBase {
    // Re-export addresses for easy reading after deployment
    address public registry;
    address public payment;

    address public constant USDC_SEPOLIA = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
    address public constant USDC_MAINNET = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;

    event Deployed(address registry, address payment, uint256 chainId);

    constructor(address usdc) {
        BaseGuardRegistry r = new BaseGuardRegistry();
        BaseGuardPayment  p = new BaseGuardPayment(usdc, 10_000, 10 * 1024 * 1024);

        r.transferOwnership(msg.sender);
        p.transferOwnership(msg.sender);

        registry = address(r);
        payment  = address(p);

        emit Deployed(registry, payment, block.chainid);
    }
}
