# Zellio Finance - RWA Smart Contracts

<div align="center">
  <img src="https://img.shields.io/badge/Security_Audit-BlitzProof_Secured-brightgreen?style=for-the-badge&logo=shield" alt="BlitzProof Secured" />
  <img src="https://img.shields.io/badge/Framework-Foundry-blue?style=for-the-badge" alt="Foundry" />
</div>

<br>

This repository contains the core smart contracts for the **Zellio Platform**, an institutional-grade Real World Asset (RWA) tokenization suite. Zellio leverages the **ERC-3643 (T-REX)** token standard, embedding compliance, identity verification, and jurisdiction-specific rules directly at the smart contract level.

## 🏗 Core Architecture

Zellio’s smart contract suite is modular and heavily oriented towards security and regulatory compliance (e.g., Shariah-compliant Sukuk, SC IEO framework, etc.).

| Contract | Description |
|---|---|
| `IdentityRegistry` | Maintains the whitelist of verified investors (KYC/AML status, investor tier). |
| `ComplianceModule` | The rules engine enforcing transfer restrictions, lock-up periods, and jurisdiction blocking. |
| `SPVFactory` | The factory contract allowing issuers to instantly deploy new ERC-3643 RWA tokens dynamically. |
| `CreditToken` | The actual RWA token contract implementing the ERC-3643 standard and calling the `ComplianceModule` on transfers. |
| `PermissionedDEX` | A non-custodial, limit-order DEX for secondary market trading. Only verified identities can trade. |
| `YieldDistributor` | Handles automated yield distribution (USDC/MYRC payouts) based on token snapshots. |

## 🚀 Getting Started

This project is built using [Foundry](https://book.getfoundry.sh/), a blazing fast, portable and modular toolkit for Ethereum application development.

### Prerequisites

- [Foundry](https://getfoundry.sh/) installed (`forge`, `cast`, `anvil`, `chisel`)

### Installation

```bash
# Install dependencies
forge install
```

### Compilation

```bash
# Compile all smart contracts
forge build
```

### Testing

Zellio uses Forge's robust testing framework. 

```bash
# Run the test suite
forge test

# Run tests with gas profiling
forge test --gas-report
```

## 📜 Deployment

1. Create a `.env` file based on your environment (ensure you have `PRIVATE_KEY` and your RPC URLs).
2. Run the deployment script via Forge:

```bash
# Deploy to Base Sepolia
forge script script/DeployZellio.s.sol:DeployZellio --rpc-url <your_rpc_url> --broadcast
```

## 🔐 Security

These contracts have undergone rigorous security analysis. 
*Note: While security audited, use these contracts in production at your own risk. The Zellio team assumes no liability for losses incurred.*

## 📄 License

MIT License. Created by Zellio Finance.
