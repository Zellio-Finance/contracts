// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "./IdentityRegistry.sol";

/**
 * @title PermissionedDEX
 * @author Zellio (aiman.eth)
 * @notice Permissioned order book DEX for trading ERC-3643 security tokens.
 *         Only verified investors can place/fill orders. 0.5% platform fee.
 *         Non-custodial: Sellers hold their tokens until filled. Requires approval.
 */
contract PermissionedDEX is Ownable {
    using SafeERC20 for IERC20;

    IdentityRegistry public immutable identityRegistry;

    uint256 public platformFeeBps = 50; // 0.5% default
    uint256 public constant MAX_FEE_BPS = 500; // 5% maximum fee limit
    address public feeRecipient;
    uint256 public orderCount;

    enum OrderType { BUY, SELL }
    enum OrderStatus { OPEN, FILLED, CANCELLED }

    struct Order {
        uint256 id;
        address trader;
        address token;          // The credit token being traded
        address quoteToken;     // Payment token (e.g. USDC)
        OrderType orderType;
        uint256 price;          // Price per token in quoteToken (18 decimals)
        uint256 amount;         // Amount of credit tokens
        uint256 filled;         // Amount already filled
        OrderStatus status;
        uint256 createdAt;
    }

    mapping(uint256 => Order) public orders;
    uint256[] public openOrderIds;

    event OrderPlaced(uint256 indexed id, address indexed trader, OrderType orderType, uint256 price, uint256 amount);
    event OrderFilled(uint256 indexed id, address indexed filler, uint256 amount, uint256 cost);
    event OrderCancelled(uint256 indexed id);

    constructor(address _identityRegistry, address _feeRecipient) Ownable() {
        identityRegistry = IdentityRegistry(_identityRegistry);
        feeRecipient = _feeRecipient;
    }

    modifier onlyVerified() {
        require(identityRegistry.isVerified(msg.sender), "Not verified investor");
        _;
    }

    /**
     * @notice Place a limit order (buy or sell).
     *         For SELL orders, user must approve DEX to spend CreditTokens.
     *         For BUY orders, user locks quote tokens (e.g., USDC) in DEX.
     */
    function placeOrder(
        address _token,
        address _quoteToken,
        OrderType _orderType,
        uint256 _price,
        uint256 _amount
    ) external onlyVerified returns (uint256) {
        require(_amount > 0, "Amount must be > 0");
        require(_price > 0, "Price must be > 0");

        orderCount++;
        orders[orderCount] = Order({
            id: orderCount,
            trader: msg.sender,
            token: _token,
            quoteToken: _quoteToken,
            orderType: _orderType,
            price: _price,
            amount: _amount,
            filled: 0,
            status: OrderStatus.OPEN,
            createdAt: block.timestamp
        });

        openOrderIds.push(orderCount);

        // Lock tokens for buyers ONLY. Sellers keep custody and use approve.
        if (_orderType == OrderType.BUY) {
            uint256 cost = (_amount * _price) / 1e18;
            IERC20(_quoteToken).safeTransferFrom(msg.sender, address(this), cost);
        } else {
            // Verify seller has given allowance to the DEX
            require(IERC20(_token).allowance(msg.sender, address(this)) >= _amount, "Insufficient allowance for SELL");
        }

        emit OrderPlaced(orderCount, msg.sender, _orderType, _price, _amount);
        return orderCount;
    }

    /**
     * @notice Fill an existing order (partial or full).
     */
    function fillOrder(uint256 _orderId, uint256 _amount) external onlyVerified {
        Order storage order = orders[_orderId];
        require(order.status == OrderStatus.OPEN, "Order not open");
        require(_amount > 0 && _amount <= order.amount - order.filled, "Invalid fill amount");

        // Checks-Effects-Interactions: Update state BEFORE external calls
        order.filled += _amount;
        if (order.filled == order.amount) {
            order.status = OrderStatus.FILLED;
        }

        uint256 cost = (_amount * order.price) / 1e18;
        uint256 fee = (cost * platformFeeBps) / 10000;

        if (order.orderType == OrderType.SELL) {
            // Filler is buying: pay quoteToken to seller, send fee to protocol
            IERC20(order.quoteToken).safeTransferFrom(msg.sender, order.trader, cost - fee);
            IERC20(order.quoteToken).safeTransferFrom(msg.sender, feeRecipient, fee);
            // Transfer CreditTokens DIRECTLY from seller (order.trader) to buyer (msg.sender)
            IERC20(order.token).safeTransferFrom(order.trader, msg.sender, _amount);
        } else {
            // Filler is selling: send CreditTokens DIRECTLY to original buyer (order.trader)
            IERC20(order.token).safeTransferFrom(msg.sender, order.trader, _amount);
            // Pay filler from locked quoteTokens
            IERC20(order.quoteToken).safeTransfer(msg.sender, cost - fee);
            IERC20(order.quoteToken).safeTransfer(feeRecipient, fee);
        }

        emit OrderFilled(_orderId, msg.sender, _amount, cost);
    }

    /**
     * @notice Cancel an open order and return locked tokens (if any).
     */
    function cancelOrder(uint256 _orderId) external {
        Order storage order = orders[_orderId];
        require(order.trader == msg.sender, "Not your order");
        require(order.status == OrderStatus.OPEN, "Cannot cancel");

        // Checks-Effects-Interactions: Update state BEFORE external calls
        order.status = OrderStatus.CANCELLED;
        uint256 remaining = order.amount - order.filled;

        // Refund locked quoteTokens for BUY orders. SELL orders are non-custodial.
        if (order.orderType == OrderType.BUY) {
            uint256 refund = (remaining * order.price) / 1e18;
            IERC20(order.quoteToken).safeTransfer(msg.sender, refund);
        }

        emit OrderCancelled(_orderId);
    }

    event PlatformFeeUpdated(uint256 oldFee, uint256 newFee);

    function setFeeRecipient(address _recipient) external onlyOwner {
        feeRecipient = _recipient;
    }

    function setPlatformFee(uint256 _newFeeBps) external onlyOwner {
        require(_newFeeBps <= MAX_FEE_BPS, "Fee exceeds maximum");
        uint256 oldFee = platformFeeBps;
        platformFeeBps = _newFeeBps;
        emit PlatformFeeUpdated(oldFee, _newFeeBps);
    }
}
