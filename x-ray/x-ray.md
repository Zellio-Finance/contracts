# X-Ray: Zellio Protocol
Analyzed branch: `main` at `6e90d8e` (nSLOC: 526)

## 1. Protocol Overview
Zellio is an institutional-grade RWA tokenization platform implementing the ERC-3643 standard for compliance-driven fractionalized assets. It features a robust access control and identity management system linked to non-custodial limit orders.

### Scope
| Subsystem | Files | Key Logic |
|-----------|-------|-----------|
| **Core** | `CreditToken.sol`, `SPVFactory.sol` | SPV deployment, ERC-3643 asset tokenization |
| **Compliance** | `ComplianceModule.sol`, `IdentityRegistry.sol` | KYC enforcement, holding periods, jurisdiction blocks |
| **Exchange** | `PermissionedDEX.sol` | Non-custodial limit order matching for verified users |
| **Yield** | `YieldDistributor.sol` | Push/pull dividend distribution in USDC |

## 2. Threat & Trust Model
**Classification:** Hybrid (Asset Tokenization / Non-Custodial Exchange)

### Actors
| Actor | Role | Capabilities |
|-------|------|--------------|
| **Protocol Admin** | `DEFAULT_ADMIN_ROLE`, `onlyOwner` | Configures global modules, pauses operations. Instant powers (no timelock). |
| **SPV Issuer** | `ISSUER_ROLE` | Mints and burns `CreditTokens`. Trusted to verify initial distribution off-chain. |
| **Compliance Agent** | `AGENT_ROLE` | Updates KYC registries, forces token recovery transfers. |
| **Verified User** | KYC'd Investor | Trades tokens on DEX, claims allocated yields. |
| **Unverified User** | Public | Cannot interact with state-changing flows beyond viewing reverting transactions. |

### Trust Boundaries
- **Admin & Issuer Trust:** The protocol explicitly trusts the Admin and Issuer not to maliciously mint supply or arbitrarily pause trading.
- **Agent Sovereignty:** The `AGENT_ROLE` has absolute authority over identity verification and can forcefully seize assets (`forcedTransfer`).
- **External Asset Trust:** Relies entirely on the security of the underlying `paymentToken` (USDC) for dividend distributions and order book settlements.

### Key Attack Surfaces
- **Issuer Compromise** &nbsp;&#91;[i-1](invariants.md#i-1)&#93; — An attacker gaining the `ISSUER_ROLE` could arbitrarily dilute token value by calling `mint()` directly to whitelisted addresses, bypassing primary sale mechanics.
- **Agent Seizure Abuse** &nbsp;&#91;[g-4](invariants.md#g-4)&#93; — Compromise of the `AGENT_ROLE` allows forced extraction of user funds regardless of typical compliance lifecycle checks.
- **DEX Order Matching** &nbsp;&#91;[x-1](invariants.md#x-1)&#93; — The matching engine in `PermissionedDEX.sol` is non-custodial but requires careful allowance tracking. A flaw in standard `safeTransferFrom` math could lead to zero-cost fills.
- **Yield DoS Vectors** — Push-based dividends (`distribute()`) loop over unbounded arrays of external addresses, exposing the protocol to gas limit reverts or USDC blacklist blockages.

## 3. Invariants & Guards
> **Catalog:** 6 Enforced Guards \| 2 Single-Contract Invariants \| 1 Cross-Contract Invariant
>
> ➜ **Full invariant catalog and derivations:** See [`invariants.md`](invariants.md)

## 4. Test Coverage & Gaps
**Status:** 2 test files with 19 test functions detected. 

### Coverage Metrics
*Coverage metrics unavailable (forge coverage failed internally, test execution existence confirmed).*

### Test Gaps
- `stateless_fuzz`: 2 detected.
- `foundry_invariant`: 0 detected. (Stateful fuzzing is highly recommended for DEX math).
- `formal_verification`: 0 detected (no Certora/Halmos/HEVM).

## 5. Git History & Dev Patterns
- **Repo Shape:** Squashed Import (92 commits, 1 unique author). All source files added in a dense 5-day window.
- **Security Hotspots:** `YieldDistributor.sol` and `SPVFactory.sol` show the highest frequency of recent modification, correlating with access control restructuring.
- **Dependencies:** Uses internalized OpenZeppelin contracts (`lib/openzeppelin-contracts`) rather than direct NPM/submodule references. Ensure modifications from upstream are tracked.

## 6. X-Ray Verdict
**Tier: FORTIFIED**

The protocol architecture is highly robust, heavily relying on established OpenZeppelin primitives and explicit Checks-Effects-Interactions flows. The primary security posture relies heavily on the integrity of the off-chain KYC onboarding process and the operational security of the `AGENT_ROLE` keys.

**Audit Preparation Action Items:**
1. Document the exact operational security (OpSec) requirements for the `ISSUER_ROLE` and `AGENT_ROLE` keys (e.g., multisig requirements).
2. Consider wrapping the `YieldDistributor` push mechanics in a `try/catch` or moving entirely to the existing pull-based fallback to eliminate USDC blacklist DoS vectors.
3. Implement stateful invariant fuzzing (`foundry_invariant`) specifically targeting the `PermissionedDEX` limit order matching logic.
