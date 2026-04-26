import { ethers } from "ethers";

export interface BaseConfig {
  rpcUrl: string;
  registryAddress: string;
}

export interface NodeMetadata {
  label: string;
  endpoint: string;
  publicKey: string;
  httpUrl: string;
  isHumanOnly: boolean;
}

const REGISTRY_ABI = [
  "function registerNode(bytes32 nodeHash, string endpoint, string publicKey, string httpUrl, bool isHumanOnly) external",
  "function isRegistered(bytes32 nodeHash) view returns (bool)",
  "function nodes(bytes32 nodeHash) view returns (address owner, string endpoint, string publicKey, string httpUrl, bool isHumanOnly, uint256 lastSeen, bool isVerified)"
];

export async function registerOnBase(
  wallet: ethers.Wallet,
  config: BaseConfig,
  metadata: NodeMetadata
): Promise<string> {
  const registry = new ethers.Contract(config.registryAddress, REGISTRY_ABI, wallet);

  // Use the label to generate a unique hash (In production, this would be the Basename namehash)
  // For now, we'll just hash the label
  const nodeHash = ethers.id(metadata.label);

  console.log(`[Base] Registering node: ${metadata.label} (${nodeHash})`);
  
  const tx = await registry.registerNode(
    nodeHash,
    metadata.endpoint,
    metadata.publicKey,
    metadata.httpUrl,
    metadata.isHumanOnly
  );

  console.log(`[Base] Transaction sent: ${tx.hash}`);
  await tx.wait();
  console.log(`[Base] Node registered successfully!`);

  return nodeHash;
}

/**
 * In a real TEE deployment on Base, this function would:
 * 1. Generate an SGX/TDX quote.
 * 2. Submit it to a Verifier contract.
 * 3. The Verifier contract would then call registry.setVerified().
 */
export async function submitTeeProof(
  wallet: ethers.Wallet,
  config: BaseConfig,
  nodeHash: string
) {
  console.log(`[Base] Submitting TEE Proof for ${nodeHash}...`);
  console.log(`[Base] (Hardware quote generation simulated)`);
  
  // For now, we simulate the verification by calling a placeholder (or just logging)
  // In a real setup, we'd call the verifier contract here.
  console.log(`[Base] TEE Verification successful (Simulation)`);
}
