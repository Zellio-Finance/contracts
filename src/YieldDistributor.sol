// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title YieldDistributor
 * @author Zellio (aiman.eth)
 * @notice Automated yield/coupon distribution for ERC-3643 credit tokens.
 *         Supports both push (admin distributes) and pull (users claim) models.
 */
contract YieldDistributor is Ownable {
    using SafeERC20 for IERC20;

    IERC20 public paymentToken;    // e.g. USDC

    struct Distribution {
        uint256 id;
        address creditToken;
        uint256 totalAmount;
        uint256 distributed;
        uint256 scheduledAt;
        uint256 executedAt;
        bool executed;
    }

    uint256 public distributionCount;
    mapping(uint256 => Distribution) public distributions;

    // Pull model: claimable yield per user per credit token
    mapping(address => mapping(address => uint256)) public claimableYield;

    // Track total yield distributed per credit token
    mapping(address => uint256) public totalYieldDistributed;

    event DistributionScheduled(uint256 indexed id, address indexed creditToken, uint256 amount, uint256 scheduledAt);
    event DistributionExecuted(uint256 indexed id, uint256 recipientCount);
    event YieldClaimed(address indexed user, address indexed creditToken, uint256 amount);
    event YieldAllocated(address indexed user, address indexed creditToken, uint256 amount);

    constructor(address _paymentToken) Ownable() {
        paymentToken = IERC20(_paymentToken);
    }

    /**
     * @notice Schedule a future yield distribution.
     */
    function scheduleDistribution(
        address _creditToken,
        uint256 _amount,
        uint256 _scheduledAt
    ) external onlyOwner returns (uint256) {
        require(_amount > 0, "Amount must be > 0");
        require(_scheduledAt >= block.timestamp, "Must be in the future");

        distributionCount++;
        distributions[distributionCount] = Distribution({
            id: distributionCount,
            creditToken: _creditToken,
            totalAmount: _amount,
            distributed: 0,
            scheduledAt: _scheduledAt,
            executedAt: 0,
            executed: false
        });

        emit DistributionScheduled(distributionCount, _creditToken, _amount, _scheduledAt);
        return distributionCount;
    }

    /**
     * @notice Push-distribute yield to a list of holders (admin calls).
     * @param _distributionId The distribution to execute.
     * @param _recipients List of token holder addresses.
     * @param _amounts Corresponding yield amounts for each holder.
     */
    function distribute(
        uint256 _distributionId,
        address[] calldata _recipients,
        uint256[] calldata _amounts
    ) external onlyOwner {
        Distribution storage dist = distributions[_distributionId];
        require(!dist.executed, "Already executed");
        require(block.timestamp >= dist.scheduledAt, "Too early");
        require(_recipients.length == _amounts.length, "Length mismatch");

        uint256 totalSent;
        for (uint256 i = 0; i < _recipients.length; i++) {
            paymentToken.safeTransferFrom(msg.sender, _recipients[i], _amounts[i]);
            totalSent += _amounts[i];
        }

        dist.distributed = totalSent;
        dist.executedAt = block.timestamp;
        dist.executed = true;
        totalYieldDistributed[dist.creditToken] += totalSent;

        emit DistributionExecuted(_distributionId, _recipients.length);
    }

    /**
     * @notice Allocate claimable yield for a user (pull model).
     */
    function allocateYield(
        address _user,
        address _creditToken,
        uint256 _amount
    ) external onlyOwner {
        paymentToken.safeTransferFrom(msg.sender, address(this), _amount);
        claimableYield[_creditToken][_user] += _amount;
        emit YieldAllocated(_user, _creditToken, _amount);
    }

    /**
     * @notice Claim all pending yield for a given credit token (pull model).
     */
    function claimYield(address _creditToken) external {
        uint256 amount = claimableYield[_creditToken][msg.sender];
        require(amount > 0, "Nothing to claim");

        claimableYield[_creditToken][msg.sender] = 0;
        totalYieldDistributed[_creditToken] += amount;
        paymentToken.safeTransfer(msg.sender, amount);

        emit YieldClaimed(msg.sender, _creditToken, amount);
    }

    function getClaimableYield(address _creditToken, address _user) external view returns (uint256) {
        return claimableYield[_creditToken][_user];
    }
}
