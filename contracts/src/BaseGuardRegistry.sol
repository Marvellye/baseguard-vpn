// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

/**
 * @title BaseGuardRegistry
 * @notice Central registry for BaseGuard VPN nodes on Base.
 *         Self-contained — no external library dependencies.
 */
contract BaseGuardRegistry {

    // ── Inline Ownable ────────────────────────────────────────────────────────
    address private _owner;
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    modifier onlyOwner() {
        require(msg.sender == _owner, "Not owner");
        _;
    }
    function owner() public view returns (address) { return _owner; }
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero address");
        emit OwnershipTransferred(_owner, newOwner);
        _owner = newOwner;
    }

    // ── Node Storage ──────────────────────────────────────────────────────────

    struct NodeInfo {
        address owner;
        string  endpoint;       // IP:Port or WS endpoint
        string  publicKey;      // WireGuard public key (base64)
        string  httpUrl;        // Registration/payment API URL
        bool    isHumanOnly;    // Requires World ID proof
        uint256 lastSeen;       // Last update timestamp
        bool    isVerified;     // TEE attestation status
    }

    mapping(bytes32 => NodeInfo) public nodes;
    bytes32[]                    public nodeHashes;
    mapping(bytes32 => bool)     public isRegistered;

    /// @notice Authorised verifier (TEE verifier contract or multisig)
    address public verifier;

    // ── Events ────────────────────────────────────────────────────────────────
    event NodeRegistered(bytes32 indexed nodeHash, string endpoint, address owner);
    event NodeUpdated   (bytes32 indexed nodeHash, string endpoint);
    event NodeVerified  (bytes32 indexed nodeHash, bool status);
    event VerifierChanged(address newVerifier);

    // ── Constructor ───────────────────────────────────────────────────────────
    constructor() {
        _owner   = msg.sender;
        verifier = msg.sender;
    }

    // ── Admin ─────────────────────────────────────────────────────────────────
    function setVerifier(address _verifier) external onlyOwner {
        verifier = _verifier;
        emit VerifierChanged(_verifier);
    }

    // ── Node Registration ─────────────────────────────────────────────────────

    /**
     * @notice Register or update a VPN node.
     * @param nodeHash   keccak256(label) — mirrors ethers.id(label) in TS.
     * @param endpoint   IP:Port or WebSocket endpoint.
     * @param publicKey  WireGuard public key (base64).
     * @param httpUrl    HTTP API base URL.
     * @param isHumanOnly Whether World ID is required for this node.
     */
    function registerNode(
        bytes32 nodeHash,
        string calldata endpoint,
        string calldata publicKey,
        string calldata httpUrl,
        bool isHumanOnly
    ) external {
        if (isRegistered[nodeHash]) {
            require(nodes[nodeHash].owner == msg.sender, "Not node owner");

            nodes[nodeHash].endpoint    = endpoint;
            nodes[nodeHash].publicKey   = publicKey;
            nodes[nodeHash].httpUrl     = httpUrl;
            nodes[nodeHash].isHumanOnly = isHumanOnly;
            nodes[nodeHash].lastSeen    = block.timestamp;

            emit NodeUpdated(nodeHash, endpoint);
        } else {
            nodes[nodeHash] = NodeInfo({
                owner:       msg.sender,
                endpoint:    endpoint,
                publicKey:   publicKey,
                httpUrl:     httpUrl,
                isHumanOnly: isHumanOnly,
                lastSeen:    block.timestamp,
                isVerified:  false
            });

            isRegistered[nodeHash] = true;
            nodeHashes.push(nodeHash);

            emit NodeRegistered(nodeHash, endpoint, msg.sender);
        }
    }

    /**
     * @notice Set attestation status for a node.
     *         Called by the verifier after validating a TEE hardware quote.
     */
    function setVerified(bytes32 nodeHash, bool status) external {
        require(msg.sender == verifier || msg.sender == _owner, "Not verifier");
        require(isRegistered[nodeHash], "Node not found");
        nodes[nodeHash].isVerified = status;
        emit NodeVerified(nodeHash, status);
    }

    // ── Views ─────────────────────────────────────────────────────────────────
    function getAllNodes()   external view returns (bytes32[] memory) { return nodeHashes; }
    function getNodeCount() external view returns (uint256)           { return nodeHashes.length; }
}
