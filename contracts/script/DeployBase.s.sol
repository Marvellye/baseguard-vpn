// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import {Script, console2} from "forge-std/Script.sol";
import {BaseGuardRegistry} from "../src/BaseGuardRegistry.sol";
import {BaseGuardPayment} from "../src/BaseGuardPayment.sol";

/**
 * @notice Deploy BaseGuard VPN contracts to Base Sepolia or Base Mainnet.
 *
 * Usage (Base Sepolia):
 *   forge script script/DeployBase.s.sol \
 *     --rpc-url https://sepolia.base.org \
 *     --broadcast \
 *     --verify \
 *     --etherscan-api-key $BASESCAN_API_KEY
 *
 * Usage (Base Mainnet):
 *   forge script script/DeployBase.s.sol \
 *     --rpc-url https://mainnet.base.org \
 *     --broadcast \
 *     --verify \
 *     --etherscan-api-key $BASESCAN_API_KEY
 */
contract DeployBase is Script {

    // Base Sepolia USDC
    address constant USDC_SEPOLIA  = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
    // Base Mainnet USDC
    address constant USDC_MAINNET  = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;

    // Payment config: 0.010000 USDC per 10 MB
    uint256 constant PRICE_PER_QUOTA  = 10_000;        // 0.01 USDC (6 decimals)
    uint256 constant BYTES_PER_QUOTA  = 10 * 1024 * 1024; // 10 MB

    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer    = vm.addr(deployerKey);

        // Detect network by chain ID
        uint256 chainId = block.chainid;
        address usdc;
        if (chainId == 84532) {
            // Base Sepolia
            usdc = USDC_SEPOLIA;
            console2.log("Deploying to Base Sepolia (84532)");
        } else if (chainId == 8453) {
            // Base Mainnet
            usdc = USDC_MAINNET;
            console2.log("Deploying to Base Mainnet (8453)");
        } else {
            revert("Unsupported chain. Use Base Sepolia (84532) or Base Mainnet (8453).");
        }

        console2.log("Deployer:   ", deployer);
        console2.log("USDC:       ", usdc);

        vm.startBroadcast(deployerKey);

        // 1. Deploy Registry
        BaseGuardRegistry registry = new BaseGuardRegistry();
        console2.log("BaseGuardRegistry:", address(registry));

        // 2. Deploy Payment contract
        BaseGuardPayment payment = new BaseGuardPayment(
            usdc,
            PRICE_PER_QUOTA,
            BYTES_PER_QUOTA
        );
        console2.log("BaseGuardPayment: ", address(payment));

        vm.stopBroadcast();

        // Print env snippet for easy copy-paste
        console2.log("\n--- .env snippet ---");
        console2.log("BASEGUARD_REGISTRY=", address(registry));
        console2.log("BASEGUARD_PAYMENT=",  address(payment));
        console2.log("BASE_RPC_URL=https://sepolia.base.org");
        console2.log("BT_CHAIN_ID=", chainId);
        console2.log("BT_USDC_CONTRACT=", usdc);
    }
}
