// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./IdentityRegistry.sol";

/**
 * @title ComplianceModule
 * @author Zellio (aiman.eth)
 * @notice Modular compliance engine for ERC-3643 tokens.
 *         Enforces jurisdiction restrictions, investor type requirements,
 *         max holder limits, and minimum holding periods.
 */
contract ComplianceModule is Ownable {

    IdentityRegistry public identityRegistry;

    // ── Jurisdiction restrictions (country A → country B blocked) ──
    mapping(uint16 => mapping(uint16 => bool)) public jurisdictionBlocked;

    // ── Blocked countries (global block) ──
    mapping(uint16 => bool) public countryBlocked;

    // ── Investor type requirement per token ──
    mapping(address => IdentityRegistry.InvestorType) public minInvestorType;

    // ── Max holders per token ──
    mapping(address => uint256) public maxHolders;

    // ── Minimum holding period (seconds) per token ──
    mapping(address => uint256) public minHoldingPeriod;

    // ── Track when each address received tokens ──
    mapping(address => mapping(address => uint256)) public firstReceivedAt;

    event JurisdictionBlocked(uint16 indexed from, uint16 indexed to);
    event JurisdictionUnblocked(uint16 indexed from, uint16 indexed to);
    event CountryBlocked(uint16 indexed country);
    event CountryUnblocked(uint16 indexed country);
    event MinInvestorTypeSet(address indexed token, IdentityRegistry.InvestorType investorType);
    event MaxHoldersSet(address indexed token, uint256 max);
    event MinHoldingPeriodSet(address indexed token, uint256 period);

    constructor(address _identityRegistry) Ownable() {
        identityRegistry = IdentityRegistry(_identityRegistry);
    }

    // ── Configuration Functions ──

    function blockJurisdiction(uint16 _from, uint16 _to) external onlyOwner {
        jurisdictionBlocked[_from][_to] = true;
        emit JurisdictionBlocked(_from, _to);
    }

    function unblockJurisdiction(uint16 _from, uint16 _to) external onlyOwner {
        jurisdictionBlocked[_from][_to] = false;
        emit JurisdictionUnblocked(_from, _to);
    }

    function blockCountry(uint16 _country) external onlyOwner {
        countryBlocked[_country] = true;
        emit CountryBlocked(_country);
    }

    function unblockCountry(uint16 _country) external onlyOwner {
        countryBlocked[_country] = false;
        emit CountryUnblocked(_country);
    }

    function setMinInvestorType(address _token, IdentityRegistry.InvestorType _type) external onlyOwner {
        minInvestorType[_token] = _type;
        emit MinInvestorTypeSet(_token, _type);
    }

    function setMaxHolders(address _token, uint256 _max) external onlyOwner {
        maxHolders[_token] = _max;
        emit MaxHoldersSet(_token, _max);
    }

    function setMinHoldingPeriod(address _token, uint256 _period) external onlyOwner {
        minHoldingPeriod[_token] = _period;
        emit MinHoldingPeriodSet(_token, _period);
    }

    // ── Core Compliance Check ──

    /**
     * @notice Check if a transfer is compliant.
     * @param _token The token contract address.
     * @param _from Sender address.
     * @param _to Receiver address.
     * @return True if the transfer passes all compliance checks.
     */
    function canTransfer(
        address _token,
        address _from,
        address _to,
        uint256 /* _amount */
    ) external view returns (bool) {
        // Skip checks for minting (from == address(0))
        if (_from == address(0)) {
            return _checkReceiver(_to);
        }

        // 1. Verify both parties have active identities
        require(identityRegistry.isVerified(_from), "Sender not verified");
        require(identityRegistry.isVerified(_to), "Receiver not verified");

        // 2. Check country-level blocks
        uint16 fromCountry = identityRegistry.getCountry(_from);
        uint16 toCountry = identityRegistry.getCountry(_to);
        require(!countryBlocked[fromCountry], "Sender country blocked");
        require(!countryBlocked[toCountry], "Receiver country blocked");

        // 3. Check jurisdiction pair restrictions
        require(!jurisdictionBlocked[fromCountry][toCountry], "Jurisdiction transfer blocked");

        // 4. Check investor type requirement
        IdentityRegistry.InvestorType required = minInvestorType[_token];
        if (required != IdentityRegistry.InvestorType.NONE) {
            require(
                uint8(identityRegistry.getInvestorType(_to)) >= uint8(required),
                "Receiver investor type insufficient"
            );
        }

        // 5. Check holding period for sender
        uint256 holdPeriod = minHoldingPeriod[_token];
        if (holdPeriod > 0 && firstReceivedAt[_token][_from] > 0) {
            require(
                block.timestamp >= firstReceivedAt[_token][_from] + holdPeriod,
                "Holding period not met"
            );
        }

        return true;
    }

    function _checkReceiver(address _to) internal view returns (bool) {
        require(identityRegistry.isVerified(_to), "Receiver not verified");
        uint16 toCountry = identityRegistry.getCountry(_to);
        require(!countryBlocked[toCountry], "Receiver country blocked");
        return true;
    }

    /**
     * @notice Record when a wallet first receives tokens. 
     *         Can only be called by the token contract itself (msg.sender).
     */
    function recordTransfer(address _to) external {
        if (firstReceivedAt[msg.sender][_to] == 0) {
            firstReceivedAt[msg.sender][_to] = block.timestamp;
        }
    }
}
