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

  // 2. Config
  const label = env("LABEL", `node-${Date.now()}`);
  const publicIp = env("PUBLIC_IP", "127.0.0.1");
  const wsPort = env("WS_PORT", "8443");
  const httpPort = env("HTTP_PORT", "8080");
  const wgPublicKey = env("WG_PUBLIC_KEY");
  const isHumanOnly = env("HUMAN_ONLY", "false") === "true";

  const baseConfig: BaseConfig = {
    rpcUrl: env("BASE_RPC_URL", "https://sepolia.base.org"),
    registryAddress: env("BASEGUARD_REGISTRY"),
  };

  const nodeMetadata: NodeMetadata = {
    label,
    endpoint: `${publicIp}:${wsPort}`,
    publicKey: wgPublicKey,
    httpUrl: `http://${publicIp}:${httpPort}`,
    isHumanOnly,
  };

  // 3. Step 1 — Register on Base
  console.log("\n--- Step 1: Base Registration ---");
  const nodeHash = await registerOnBase(baseWallet, baseConfig, nodeMetadata);

  // 4. Step 2 — Submit TEE Proof to Base Verifier
  console.log("\n--- Step 2: TEE Attestation (Base) ---");
  try {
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
  console.log(`Endpoint:    ${nodeMetadata.endpoint}`);
  console.log(`Human Only:  ${isHumanOnly}`);
}

main().catch((err) => {
  console.error("Fatal:", err);
  process.exit(1);
});
