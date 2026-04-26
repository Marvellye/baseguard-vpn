// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title BaseGuardRegistry
 * @notice Central registry for BaseGuard VPN nodes.
 *         Stores node metadata and tracks TEE attestation status.
 */
contract BaseGuardRegistry is Ownable {
    struct NodeInfo {
        address owner;
        string endpoint;      // IP:Port or Domain
        string publicKey;     // WireGuard Public Key
        string httpUrl;       // Registration API URL
        bool isHumanOnly;     // World ID requirement
        uint256 lastSeen;     // Heartbeat/Update timestamp
        bool isVerified;      // TEE Attestation status
    }

    /// @notice mapping of Basename node hash -> NodeInfo
    mapping(bytes32 => NodeInfo) public nodes;
    
    /// @notice list of all active node hashes
    bytes32[] public nodeHashes;
    
    /// @notice mapping to check if a node is in the list
    mapping(bytes32 => bool) public isRegistered;

    /// @notice authorized verifier address (e.g. an SGX/TDX quote verifier)
    address public verifier;

    event NodeRegistered(bytes32 indexed nodeHash, string endpoint, address owner);
    event NodeUpdated(bytes32 indexed nodeHash, string endpoint);
    event NodeVerified(bytes32 indexed nodeHash, bool status);
    event VerifierChanged(address newVerifier);

    error NotNodeOwner();
    error NotVerifier();
    error NodeNotFound();

    modifier onlyNodeOwner(bytes32 nodeHash) {
        if (nodes[nodeHash].owner != msg.sender) revert NotNodeOwner();
        _;
    }

    modifier onlyVerifier() {
        if (msg.sender != verifier && msg.sender != owner()) revert NotVerifier();
        _;
    }

    constructor() Ownable() {
        verifier = msg.sender;
    }

    function setVerifier(address _verifier) external onlyOwner {
        verifier = _verifier;
        emit VerifierChanged(_verifier);
    }

    /**
     * @notice Register or update a VPN node.
     * @param nodeHash The Basename hash (ENS namehash).
     * @param endpoint The IP:Port or WS endpoint.
     * @param publicKey The WireGuard public key.
     * @param httpUrl The API URL for payments.
     * @param isHumanOnly Whether World ID is required.
     */
    function registerNode(
        bytes32 nodeHash,
        string calldata endpoint,
        string calldata publicKey,
        string calldata httpUrl,
        bool isHumanOnly
    ) external {
        if (isRegistered[nodeHash]) {
            if (nodes[nodeHash].owner != msg.sender) revert NotNodeOwner();
            
            nodes[nodeHash].endpoint = endpoint;
            nodes[nodeHash].publicKey = publicKey;
            nodes[nodeHash].httpUrl = httpUrl;
            nodes[nodeHash].isHumanOnly = isHumanOnly;
            nodes[nodeHash].lastSeen = block.timestamp;
            
            emit NodeUpdated(nodeHash, endpoint);
        } else {
            nodes[nodeHash] = NodeInfo({
                owner: msg.sender,
                endpoint: endpoint,
                publicKey: publicKey,
                httpUrl: httpUrl,
                isHumanOnly: isHumanOnly,
                lastSeen: block.timestamp,
                isVerified: false // Needs attestation
            });
            
            isRegistered[nodeHash] = true;
            nodeHashes.push(nodeHash);
            
            emit NodeRegistered(nodeHash, endpoint, msg.sender);
        }
    }

    /**
     * @notice Set the verification status of a node.
     *         Called by a TEE Verifier contract after validating a hardware quote.
     */
    function setVerified(bytes32 nodeHash, bool status) external onlyVerifier {
        if (!isRegistered[nodeHash]) revert NodeNotFound();
        nodes[nodeHash].isVerified = status;
        emit NodeVerified(nodeHash, status);
    }

    function getAllNodes() external view returns (bytes32[] memory) {
        return nodeHashes;
    }

    function getNodeCount() external view returns (uint256) {
        return nodeHashes.length;
    }
}
