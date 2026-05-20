// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/Pausable.sol";
import "./IdentityRegistry.sol";
import "./ComplianceModule.sol";


/**
 * @title CreditToken
 * @author Zellio (aiman.eth)
 * @notice ERC-3643 compliant security token for tokenized private credit.
 *         All transfers are gated by the ComplianceModule and IdentityRegistry.
 *         Supports mint, burn, forced transfer, and pause functionality.
 */
contract CreditToken is ERC20, AccessControl, Pausable {

    bytes32 public constant AGENT_ROLE = keccak256("AGENT_ROLE");
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");

    IdentityRegistry public identityRegistry;
    ComplianceModule public complianceModule;

    string public assetName;
    string public jurisdiction;
    uint256 public maturityDate;
    uint256 public targetAPY;       // basis points (e.g. 1250 = 12.50%)
    uint256 public totalIssuance;

    event ForcedTransfer(address indexed from, address indexed to, uint256 amount, string reason);
    event TokensFrozen(address indexed wallet, uint256 amount);
    event ComplianceModuleUpdated(address indexed newModule);
    event IdentityRegistryUpdated(address indexed newRegistry);

    constructor(
        string memory _name,
        string memory _symbol,
        address _identityRegistry,
        address _complianceModule,
        string memory _assetName,
        string memory _jurisdiction,
        uint256 _maturityDate,
        uint256 _targetAPY
    ) ERC20(_name, _symbol) {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(AGENT_ROLE, msg.sender);
        _grantRole(ISSUER_ROLE, msg.sender);

        identityRegistry = IdentityRegistry(_identityRegistry);
        complianceModule = ComplianceModule(_complianceModule);

        assetName = _assetName;
        jurisdiction = _jurisdiction;
        maturityDate = _maturityDate;
        targetAPY = _targetAPY;
    }

    // ── Mint & Burn ──

    function mint(address _to, uint256 _amount) external onlyRole(ISSUER_ROLE) whenNotPaused {
        require(identityRegistry.isVerified(_to), "Receiver not verified");
        totalIssuance += _amount;
        _mint(_to, _amount);
        complianceModule.recordTransfer(_to);
    }

    function burn(address _from, uint256 _amount) external onlyRole(ISSUER_ROLE) {
        _burn(_from, _amount);
        totalIssuance -= _amount;
    }

    // ── Forced Transfer (regulatory override) ──

    function forcedTransfer(
        address _from,
        address _to,
        uint256 _amount,
        string calldata _reason
    ) external onlyRole(AGENT_ROLE) {
        _transfer(_from, _to, _amount);
        emit ForcedTransfer(_from, _to, _amount, _reason);
    }

    // ── Compliance-Gated Transfers ──

    function _beforeTokenTransfer(address from, address to, uint256 amount) internal virtual override {
        super._beforeTokenTransfer(from, to, amount);
        // Skip compliance for mint/burn (from or to == address(0))
        if (from != address(0) && to != address(0)) {
            _requireNotPaused();
            require(
                complianceModule.canTransfer(address(this), from, to, amount),
                "Transfer not compliant"
            );
            complianceModule.recordTransfer(to);
        }
    }

    // ── Admin Functions ──

    function setComplianceModule(address _module) external onlyRole(DEFAULT_ADMIN_ROLE) {
        complianceModule = ComplianceModule(_module);
        emit ComplianceModuleUpdated(_module);
    }

    function setIdentityRegistry(address _registry) external onlyRole(DEFAULT_ADMIN_ROLE) {
        identityRegistry = IdentityRegistry(_registry);
        emit IdentityRegistryUpdated(_registry);
    }

    function pause() external onlyRole(AGENT_ROLE) { _pause(); }
    function unpause() external onlyRole(AGENT_ROLE) { _unpause(); }

    // ── View Functions ──

    function getAssetDetails() external view returns (
        string memory, string memory, uint256, uint256, uint256
    ) {
        return (assetName, jurisdiction, maturityDate, targetAPY, totalIssuance);
    }
}
