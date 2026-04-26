// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

// ── IERC20 interface (file scope) ────────────────────────────────────────────
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
}

/**
 * @title BaseGuardPayment
 * @notice USDC payment settlement for BaseGuard VPN nodes on Base.
 *         Self-contained — no external library dependencies.
 *
 * Flow:
 *  1. Client approves this contract to spend their USDC
 *     (or signs an EIP-3009 authorization).
 *  2. VPN server tracks bandwidth usage per peer wallet.
 *  3. When a quota period ends, the server calls settle() to pull USDC.
 *  4. Node operator calls withdraw() to claim accumulated USDC.
 */
contract BaseGuardPayment {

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

    // ── State ─────────────────────────────────────────────────────────────────

    /// @notice USDC contract on Base
    /// Sepolia:  0x036CbD53842c5426634e7929541eC2318f3dCF7e
    /// Mainnet:  0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913
    IERC20 public immutable usdc;

    /// @notice Price per quota (USDC 6-decimal units). Default: 0.010000 USDC
    uint256 public pricePerQuota;

    /// @notice Bytes per quota period. Default: 10 MB
    uint256 public bytesPerQuota;

    /// @notice Accumulated USDC for each VPN node operator
    mapping(address => uint256) public balances;

    /// @notice VPN nodes authorised to call settle()
    mapping(address => bool) public authorizedNodes;

    // ── Events ────────────────────────────────────────────────────────────────
    event PaymentSettled(address indexed user, address indexed node, uint256 amount);
    event NodeAuthorized(address indexed node, bool status);
    event Withdrawn(address indexed node, uint256 amount);
    event PriceUpdated(uint256 pricePerQuota, uint256 bytesPerQuota);

    // ── Modifiers ─────────────────────────────────────────────────────────────
    modifier onlyNode() {
        require(authorizedNodes[msg.sender] || msg.sender == _owner, "Not authorized node");
        _;
    }

    // ── Constructor ───────────────────────────────────────────────────────────
    constructor(address _usdc, uint256 _pricePerQuota, uint256 _bytesPerQuota) {
        _owner        = msg.sender;
        usdc          = IERC20(_usdc);
        pricePerQuota = _pricePerQuota;
        bytesPerQuota = _bytesPerQuota;
    }

    // ── Admin ─────────────────────────────────────────────────────────────────
    function setNodeAuthorized(address node, bool status) external onlyOwner {
        authorizedNodes[node] = status;
        emit NodeAuthorized(node, status);
    }

    function setPrice(uint256 _pricePerQuota, uint256 _bytesPerQuota) external onlyOwner {
        pricePerQuota = _pricePerQuota;
        bytesPerQuota = _bytesPerQuota;
        emit PriceUpdated(_pricePerQuota, _bytesPerQuota);
    }

    // ── Settlement ────────────────────────────────────────────────────────────

    /**
     * @notice Pull USDC from a client for consumed quota.
     *         Client must have approved this contract first.
     */
    function settle(address user, uint256 quotaCount) external onlyNode {
        uint256 amount = pricePerQuota * quotaCount;
        require(usdc.allowance(user, address(this)) >= amount, "Insufficient allowance");
        require(usdc.transferFrom(user, address(this), amount), "Transfer failed");
        balances[msg.sender] += amount;
        emit PaymentSettled(user, msg.sender, amount);
    }

    /**
     * @notice Settle using EIP-3009 TransferWithAuthorization (gasless approval).
     *         Client signs off-chain, node submits the tx.
     */
    function settleWithAuthorization(
        address user,
        uint256 quotaCount,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8   v,
        bytes32 r,
        bytes32 s
    ) external onlyNode {
        uint256 amount = pricePerQuota * quotaCount;
        (bool ok, bytes memory result) = address(usdc).call(
            abi.encodeWithSignature(
                "transferWithAuthorization(address,address,uint256,uint256,uint256,bytes32,uint8,bytes32,bytes32)",
                user, address(this), amount, validAfter, validBefore, nonce, v, r, s
            )
        );
        if (!ok) {
            if (result.length > 0) {
                assembly { revert(add(result, 32), mload(result)) }
            }
            revert("EIP-3009 transfer failed");
        }
        balances[msg.sender] += amount;
        emit PaymentSettled(user, msg.sender, amount);
    }

    // ── Withdrawal ────────────────────────────────────────────────────────────

    /// @notice Node operator withdraws their accumulated USDC.
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Nothing to withdraw");
        balances[msg.sender] = 0;
        require(usdc.transfer(msg.sender, amount), "Transfer failed");
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Emergency token recovery (owner only).
    function recoverTokens(address token, uint256 amount) external onlyOwner {
        require(IERC20(token).transfer(_owner, amount), "Recovery transfer failed");
    }
}
