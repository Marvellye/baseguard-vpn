// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title BaseGuardPayment
 * @notice Handles USDC payment settlement for BaseGuard VPN nodes on Base.
 *
 * Flow:
 *  1. User pre-approves this contract OR signs an EIP-3009 authorization.
 *  2. VPN server tracks bandwidth usage per peer wallet.
 *  3. When a quota period ends, the server calls `settle()` to pull USDC.
 *  4. Node operator can `withdraw()` accumulated USDC at any time.
 *
 * EIP-3009 (TransferWithAuthorization) is verified against the Base USDC contract.
 */
contract BaseGuardPayment is Ownable {

    /// @notice Base USDC contract
    /// Sepolia:  0x036CbD53842c5426634e7929541eC2318f3dCF7e
    /// Mainnet:  0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913
    IERC20 public immutable usdc;

    /// @notice Price per quota (in USDC micro-units, 6 decimals).
    ///         Default: 10_000 = 0.010000 USDC per 10 MB
    uint256 public pricePerQuota;

    /// @notice Bytes per quota period (default: 10 MB)
    uint256 public bytesPerQuota;

    /// @notice Accumulated USDC owed to each node operator
    mapping(address => uint256) public balances;

    /// @notice Authorized VPN node operators (can call settle)
    mapping(address => bool) public authorizedNodes;

    event PaymentSettled(address indexed user, address indexed node, uint256 amount);
    event NodeAuthorized(address indexed node, bool status);
    event Withdrawn(address indexed node, uint256 amount);
    event PriceUpdated(uint256 newPrice, uint256 newBytesPerQuota);

    error NotAuthorizedNode();
    error InsufficientAllowance();
    error TransferFailed();
    error NothingToWithdraw();

    modifier onlyNode() {
        if (!authorizedNodes[msg.sender] && msg.sender != owner()) revert NotAuthorizedNode();
        _;
    }

    constructor(
        address _usdc,
        uint256 _pricePerQuota,
        uint256 _bytesPerQuota
    ) Ownable() {
        usdc = IERC20(_usdc);
        pricePerQuota = _pricePerQuota;
        bytesPerQuota = _bytesPerQuota;
    }

    /// @notice Authorize or revoke a VPN node operator.
    function setNodeAuthorized(address node, bool status) external onlyOwner {
        authorizedNodes[node] = status;
        emit NodeAuthorized(node, status);
    }

    /// @notice Update the price and quota size.
    function setPrice(uint256 _pricePerQuota, uint256 _bytesPerQuota) external onlyOwner {
        pricePerQuota = _pricePerQuota;
        bytesPerQuota = _bytesPerQuota;
        emit PriceUpdated(_pricePerQuota, _bytesPerQuota);
    }

    /**
     * @notice Pull USDC from a user for a given number of consumed quotas.
     *         The user must have approved this contract to spend their USDC.
     * @param user         The VPN client wallet.
     * @param quotaCount   Number of quota periods consumed.
     */
    function settle(address user, uint256 quotaCount) external onlyNode {
        uint256 amount = pricePerQuota * quotaCount;
        if (usdc.allowance(user, address(this)) < amount) revert InsufficientAllowance();

        bool ok = usdc.transferFrom(user, address(this), amount);
        if (!ok) revert TransferFailed();

        balances[msg.sender] += amount;
        emit PaymentSettled(user, msg.sender, amount);
    }

    /**
     * @notice Settle using an EIP-3009 TransferWithAuthorization signature.
     *         This allows gasless payment approvals — users sign off-chain,
     *         the VPN server submits the tx.
     */
    function settleWithAuthorization(
        address user,
        uint256 quotaCount,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external onlyNode {
        uint256 amount = pricePerQuota * quotaCount;

        // Call USDC's transferWithAuthorization (EIP-3009)
        // Interface: transferWithAuthorization(from, to, value, validAfter, validBefore, nonce, v, r, s)
        (bool ok, bytes memory result) = address(usdc).call(
            abi.encodeWithSignature(
                "transferWithAuthorization(address,address,uint256,uint256,uint256,bytes32,uint8,bytes32,bytes32)",
                user,
                address(this),
                amount,
                validAfter,
                validBefore,
                nonce,
                v,
                r,
                s
            )
        );

        if (!ok) {
            // Bubble up the revert reason
            if (result.length > 0) {
                assembly { revert(add(result, 32), mload(result)) }
            }
            revert TransferFailed();
        }

        balances[msg.sender] += amount;
        emit PaymentSettled(user, msg.sender, amount);
    }

    /// @notice Node operator withdraws their accumulated USDC.
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        if (amount == 0) revert NothingToWithdraw();
        balances[msg.sender] = 0;
        bool ok = usdc.transfer(msg.sender, amount);
        if (!ok) revert TransferFailed();
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Emergency: owner can recover any accidentally sent tokens.
    function recoverTokens(address token, uint256 amount) external onlyOwner {
        IERC20(token).transfer(owner(), amount);
    }
}
