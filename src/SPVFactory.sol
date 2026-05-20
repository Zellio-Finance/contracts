// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./CreditToken.sol";

/**
 * @title SPVFactory
 * @author Zellio (aiman.eth)
 * @notice Factory contract for creating tokenized SPV-backed credit instruments.
 *         Each SPV deployment creates a new CreditToken with its own compliance config.
 */
contract SPVFactory is Ownable {

    struct SPV {
        uint256 id;
        string name;
        string assetClass;
        address tokenAddress;
        address issuer;
        uint256 createdAt;
        bool active;
    }

    uint256 public spvCount;
    mapping(uint256 => SPV) public spvs;
    mapping(address => uint256[]) public issuerSPVs;

    address public identityRegistry;
    address public complianceModule;

    event SPVCreated(uint256 indexed id, string name, address indexed issuer, address tokenAddress);
    event SPVDeactivated(uint256 indexed id);

    constructor(address _identityRegistry, address _complianceModule) Ownable() {
        identityRegistry = _identityRegistry;
        complianceModule = _complianceModule;
    }

    struct CreateSPVParams {
        string name;
        string assetClass;
        string tokenName;
        string tokenSymbol;
        string jurisdiction;
        uint256 maturityDate;
        uint256 targetAPY;
    }

    /**
     * @notice Create a new SPV and deploy its CreditToken.
     */
    function createSPV(CreateSPVParams calldata params) external returns (uint256 spvId, address tokenAddress) {
        spvCount++;
        spvId = spvCount;

        // Deploy new CreditToken for this SPV
        CreditToken token = new CreditToken(
            params.tokenName,
            params.tokenSymbol,
            identityRegistry,
            complianceModule,
            params.name,
            params.jurisdiction,
            params.maturityDate,
            params.targetAPY
        );

        tokenAddress = address(token);

        // Grant issuer role to the caller
        token.grantRole(token.ISSUER_ROLE(), msg.sender);
        token.grantRole(token.AGENT_ROLE(), msg.sender);

        // [H-01 FIX] Transfer DEFAULT_ADMIN_ROLE to the SPV creator
        // so they can manage compliance modules and identity registries.
        token.grantRole(token.DEFAULT_ADMIN_ROLE(), msg.sender);
        token.renounceRole(token.DEFAULT_ADMIN_ROLE(), address(this));

        spvs[spvId] = SPV({
            id: spvId,
            name: params.name,
            assetClass: params.assetClass,
            tokenAddress: tokenAddress,
            issuer: msg.sender,
            createdAt: block.timestamp,
            active: true
        });

        issuerSPVs[msg.sender].push(spvId);

        emit SPVCreated(spvId, params.name, msg.sender, tokenAddress);
    }

    function deactivateSPV(uint256 _spvId) external onlyOwner {
        require(spvs[_spvId].active, "Already inactive");
        spvs[_spvId].active = false;
        emit SPVDeactivated(_spvId);
    }

    function getSPV(uint256 _spvId) external view returns (SPV memory) {
        return spvs[_spvId];
    }

    function getIssuerSPVs(address _issuer) external view returns (uint256[] memory) {
        return issuerSPVs[_issuer];
    }
}
