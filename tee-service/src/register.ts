import "dotenv/config";
import { ethers } from "ethers";
import { registerOnBase, submitTeeProof, type BaseConfig, type NodeMetadata } from "./utils/base.js";

function env(key: string, fallback?: string): string {
  const val = process.env[key] ?? fallback;
  if (!val) throw new Error(`Missing env var: ${key}`);
  return val;
}

async function main() {
  console.log("=== BaseGuard VPN Node Registration ===\n");

  // 1. Setup Base wallet
  const privateKey = env("PRIVATE_KEY");
  const baseProvider = new ethers.JsonRpcProvider(env("BASE_RPC_URL", "https://sepolia.base.org"));
  const baseWallet = new ethers.Wallet(privateKey, baseProvider);

  console.log(`[Init] Wallet address: ${baseWallet.address}`);

  // 2. Config from .env
  const label = env("NODE_LABEL", `node-${Date.now()}`);
  const endpoint = env("NODE_ENDPOINT");
  const wgPublicKey = env("WIREGUARD_PUBKEY");
  const httpUrl = env("NODE_HTTP_URL");
  const isHumanOnly = env("NODE_HUMAN_ONLY", "false") === "true";

  const baseConfig: BaseConfig = {
    rpcUrl: env("BASE_RPC_URL", "https://sepolia.base.org"),
    registryAddress: env("BASEGUARD_REGISTRY"),
  };

  const nodeMetadata: NodeMetadata = {
    label,
    endpoint,
    publicKey: wgPublicKey,
    httpUrl,
    isHumanOnly,
  };

  // 3. Step 1 — Register on Base
  console.log("\n--- Step 1: Base Registration ---");
  const nodeHash = await registerOnBase(baseWallet, baseConfig, nodeMetadata);

  // 4. Step 2 — Submit TEE Proof to Base Verifier
  console.log("\n--- Step 2: TEE Attestation (Base) ---");
  try {
    // In a real TEE, this would generate and submit a quote.
    // For now, it stubs the attestation process on Base.
    await submitTeeProof(baseWallet, baseConfig, nodeHash);
  } catch (err) {
    console.error(`[Base] Attestation failed:`, err);
    console.log("[Base] Clients will see this node as unverified.");
  }

  // 5. Summary
  console.log("\n=== BaseGuard Registration Complete ===");
  console.log(`Label:       ${label}`);
  console.log(`Node Hash:   ${nodeHash}`);
  console.log(`Public Key:  ${wgPublicKey}`);
  console.log(`Endpoint:    ${endpoint}`);
  console.log(`Human Only:  ${isHumanOnly}`);
}

main().catch((err) => {
  console.error("Fatal:", err);
  process.exit(1);
});
