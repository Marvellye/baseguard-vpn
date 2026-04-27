use sha3::{Digest, Keccak256};
use serde::{Deserialize, Serialize};

/// Base Sepolia RPC — swap for mainnet when ready
const BASE_RPC_URL: &str = "https://sepolia.base.org";

/// BaseGuardRegistry ABI selector for `nodes(bytes32)`:
/// keccak256("nodes(bytes32)")[0..4] = 0x09a40d20
/// Returns: (address owner, string endpoint, string publicKey, string httpUrl, bool isHumanOnly, uint256 lastSeen, bool isVerified)
const NODES_SELECTOR: [u8; 4] = [0x09, 0xa4, 0x0d, 0x20];

/// Default BaseGuard Registry address on Base Sepolia
/// TODO: Update after contract deployment
const DEFAULT_REGISTRY: &str = "0x373faE9Bd443457722dc061EE1f2Be3C08f1811a";

fn registry_address() -> String {
    std::env::var("BASEGUARD_REGISTRY").unwrap_or_else(|_| DEFAULT_REGISTRY.to_string())
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VpnNodeInfo {
    pub ens_name:   String,
    pub is_human:   bool,
    pub endpoint:   String,
    pub http:       String,
    pub public_key: String,
    pub is_verified: bool,
}

/// Resolve a BaseGuard node by its label (Basename handle).
/// The nodeHash = keccak256(label).
pub async fn resolve_vpn_node(name: &str) -> Result<VpnNodeInfo, String> {
    // Strip the .base.eth suffix if present, just use the label root
    let label = name
        .trim_end_matches(".base.eth")
        .trim_end_matches(".baseguard.base.eth")
        .split('.')
        .next()
        .unwrap_or(name);

    let node_hash = keccak256_id(label);
    let registry  = registry_address();

    log::info!("[registry] Resolving label={label} hash=0x{}", hex::encode(&node_hash));

    let node_info = fetch_node(&registry, &node_hash).await?;

    if node_info.endpoint.is_empty() && node_info.http.is_empty() {
        return Err(format!("No BaseGuard node found for '{name}'"));
    }

    Ok(VpnNodeInfo {
        ens_name:    name.to_string(),
        is_human:    node_info.is_human,
        endpoint:    node_info.endpoint,
        http:        node_info.http,
        public_key:  node_info.public_key,
        is_verified: node_info.is_verified,
    })
}

struct RawNode {
    endpoint:    String,
    public_key:  String,
    http:        String,
    is_human:    bool,
    is_verified: bool,
}

/// Call `nodes(bytes32)` on the BaseGuardRegistry via eth_call.
async fn fetch_node(registry: &str, node_hash: &[u8; 32]) -> Result<RawNode, String> {
    // ABI-encode nodes(bytes32) call
    let mut calldata = Vec::with_capacity(36);
    calldata.extend_from_slice(&NODES_SELECTOR);
    calldata.extend_from_slice(node_hash);

    let data_hex = format!("0x{}", hex::encode(&calldata));

    let body = serde_json::json!({
        "jsonrpc": "2.0",
        "method":  "eth_call",
        "params":  [{ "to": registry, "data": data_hex }, "latest"],
        "id":       1
    });

    let client = reqwest::Client::builder()
        .user_agent("BaseGuardVPN/1.0")
        .timeout(std::time::Duration::from_secs(8))
        .build()
        .map_err(|e| format!("HTTP client error: {e}"))?;

    let resp: serde_json::Value = client
        .post(BASE_RPC_URL)
        .json(&body)
        .send()
        .await
        .map_err(|e| format!("RPC call failed: {e}"))?
        .json()
        .await
        .map_err(|e| format!("RPC parse failed: {e}"))?;

    if let Some(err) = resp.get("error") {
        return Err(format!("RPC error: {err}"));
    }

    let result_hex = resp["result"].as_str().unwrap_or("0x");
    if result_hex == "0x" || result_hex.len() < 10 {
        return Ok(RawNode {
            endpoint:    String::new(),
            public_key:  String::new(),
            http:        String::new(),
            is_human:    false,
            is_verified: false,
        });
    }

    let bytes = hex::decode(result_hex.strip_prefix("0x").unwrap_or(result_hex))
        .map_err(|_| "hex decode failed")?;

    decode_node_result(&bytes)
}

/// Decode the ABI-encoded return value of `nodes(bytes32)`.
///
/// Struct layout (7 fields):
///  slot 0  (0x000): address owner      — static, 20 bytes right-aligned in 32
///  slot 1  (0x020): string endpoint    — dynamic, offset pointer
///  slot 2  (0x040): string publicKey   — dynamic, offset pointer
///  slot 3  (0x060): string httpUrl     — dynamic, offset pointer
///  slot 4  (0x080): bool isHumanOnly   — static
///  slot 5  (0x0a0): uint256 lastSeen   — static
///  slot 6  (0x0c0): bool isVerified    — static
fn decode_node_result(bytes: &[u8]) -> Result<RawNode, String> {
    if bytes.len() < 7 * 32 {
        return Ok(RawNode {
            endpoint:    String::new(),
            public_key:  String::new(),
            http:        String::new(),
            is_human:    false,
            is_verified: false,
        });
    }

    // slot 1: offset for `endpoint` string
    let ep_offset   = read_usize(&bytes[32..64]);
    // slot 2: offset for `publicKey` string
    let pk_offset   = read_usize(&bytes[64..96]);
    // slot 3: offset for `httpUrl` string
    let http_offset = read_usize(&bytes[96..128]);
    // slot 4: bool isHumanOnly
    let is_human    = bytes[128 + 31] != 0;
    // slot 6: bool isVerified (skip slot 5 = lastSeen)
    let is_verified = bytes[192 + 31] != 0;

    let endpoint   = decode_string(bytes, ep_offset)?;
    let public_key = decode_string(bytes, pk_offset)?;
    let http       = decode_string(bytes, http_offset)?;

    Ok(RawNode { endpoint, public_key, http, is_human, is_verified })
}

fn decode_string(bytes: &[u8], offset: usize) -> Result<String, String> {
    if offset + 32 > bytes.len() {
        return Ok(String::new());
    }
    let len = read_usize(&bytes[offset..offset + 32]);
    if len == 0 {
        return Ok(String::new());
    }
    if offset + 32 + len > bytes.len() {
        return Ok(String::new());
    }
    let s = String::from_utf8_lossy(&bytes[offset + 32..offset + 32 + len]);
    Ok(s.to_string())
}

/// keccak256(label) — mirrors ethers.id() in the TypeScript tee-service
fn keccak256_id(label: &str) -> [u8; 32] {
    Keccak256::digest(label.as_bytes()).into()
}

fn read_usize(bytes: &[u8]) -> usize {
    if bytes.len() < 32 { return 0; }
    let mut buf = [0u8; 8];
    buf.copy_from_slice(&bytes[24..32]);
    u64::from_be_bytes(buf) as usize
}
