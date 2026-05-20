// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title IdentityRegistry
 * @author Zellio (aiman.eth)
 * @notice Manages on-chain identity records for ERC-3643 compliant token transfers.
 *         Each address is mapped to a country code, investor type, and verification status.
 */
contract IdentityRegistry is AccessControl {

    bytes32 public constant AGENT_ROLE = keccak256("AGENT_ROLE");

    enum InvestorType { NONE, RETAIL, ACCREDITED, INSTITUTIONAL }

    struct Identity {
        uint16 country;          // ISO 3166-1 numeric (e.g. 458 = MY, 608 = PH)
        InvestorType investorType;
        bool verified;
        uint256 verifiedAt;
        uint256 expiresAt;
    }

    mapping(address => Identity) private _identities;
    address[] private _registeredAddresses;
    uint256 public identityCount;

    event IdentityRegistered(address indexed wallet, uint16 country, InvestorType investorType);
    event IdentityRemoved(address indexed wallet);
    event IdentityUpdated(address indexed wallet, uint16 country, InvestorType investorType);

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(AGENT_ROLE, msg.sender);
    }

    /**
     * @notice Register a new identity for a wallet address.
     * @param _wallet The address to register.
     * @param _country ISO 3166-1 numeric country code.
     * @param _investorType The type of investor.
     * @param _validityDuration How long this identity is valid (seconds).
     */
    function registerIdentity(
        address _wallet,
        uint16 _country,
        InvestorType _investorType,
        uint256 _validityDuration
    ) external onlyRole(AGENT_ROLE) {
        require(_wallet != address(0), "Invalid address");
        require(!_identities[_wallet].verified, "Already registered");
        require(_investorType != InvestorType.NONE, "Invalid investor type");

        bool isNew = _identities[_wallet].expiresAt == 0;

        _identities[_wallet] = Identity({
            country: _country,
            investorType: _investorType,
            verified: true,
            verifiedAt: block.timestamp,
            expiresAt: block.timestamp + _validityDuration
        });

        if (isNew) {
            _registeredAddresses.push(_wallet);
        }
        identityCount++;

        emit IdentityRegistered(_wallet, _country, _investorType);
    }

    /**
     * @notice Remove an identity (revoke verification).
     */
    function removeIdentity(address _wallet) external onlyRole(AGENT_ROLE) {
        require(_identities[_wallet].verified, "Not registered");
        _identities[_wallet].verified = false;
        identityCount--;
        emit IdentityRemoved(_wallet);
    }

    /**
     * @notice Update an existing identity's details.
     */
    function updateIdentity(
        address _wallet,
        uint16 _country,
        InvestorType _investorType,
        uint256 _validityDuration
    ) external onlyRole(AGENT_ROLE) {
        require(_identities[_wallet].verified, "Not registered");
        _identities[_wallet].country = _country;
        _identities[_wallet].investorType = _investorType;
        _identities[_wallet].expiresAt = block.timestamp + _validityDuration;
        emit IdentityUpdated(_wallet, _country, _investorType);
    }

    // ── View Functions ──

    function isVerified(address _wallet) external view returns (bool) {
        Identity storage id = _identities[_wallet];
        return id.verified && block.timestamp <= id.expiresAt;
    }

    function getCountry(address _wallet) external view returns (uint16) {
        return _identities[_wallet].country;
    }

    function getInvestorType(address _wallet) external view returns (InvestorType) {
        return _identities[_wallet].investorType;
    }

    function getIdentity(address _wallet) external view returns (Identity memory) {
        return _identities[_wallet];
    }
}
