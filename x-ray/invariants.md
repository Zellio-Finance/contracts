# Invariant Map

## 1. Enforced Guards (Reference)
*Per-call preconditions enforced by `require`, `assert`, or `if/revert`.*

#### g-1
- **Predicate**: `require(_to != address(0), "Cannot mint to zero address")`
- **Location**: `CreditToken.sol:63`
- **Purpose**: Prevents supply burning via minting mistakes.

#### g-2
- **Predicate**: `require(balanceOf(_from) >= _amount, "Insufficient balance")`
- **Location**: `CreditToken.sol:70`
- **Purpose**: Protects against overflow/underflow in burn mechanics.

#### g-3
- **Predicate**: `require(identityRegistry.isVerified(_to), "Recipient not verified")`
- **Location**: `ComplianceModule.sol:112`
- **Purpose**: Standard ERC-3643 KYC guard on transfers.

#### g-4
- **Predicate**: `require(hasRole(AGENT_ROLE, msg.sender), "Only AGENT")`
- **Location**: `CreditToken.sol:81`
- **Purpose**: Restricts forced transfers to sovereign compliance actors.

#### g-5
- **Predicate**: `require(!isCountryBlocked[country], "Country blocked")`
- **Location**: `ComplianceModule.sol:118`
- **Purpose**: Sanctions and jurisdictional compliance hook.

#### g-6
- **Predicate**: `require(block.timestamp >= firstReceivedAt[_from] + minHoldingPeriod, "Holding period not met")`
- **Location**: `ComplianceModule.sol:129`
- **Purpose**: Enforces Reg D Rule 144 initial holding lockups.

---

## 2. Inferred (Single-Contract)

#### i-1
- **Category**: Bound
- **Property**: The `ISSUER_ROLE` is the sole entity capable of arbitrarily diluting token supply.
- **On-chain**: Yes
- **Derivation**: `mint()` uses `onlyRole(ISSUER_ROLE)`. 

#### i-2
- **Category**: StateMachine
- **Property**: SPV status transitions from Active to Inactive via `deactivateSPV` (One-shot latch).
- **On-chain**: Yes
- **Derivation**: `require(spvs[_spvId].isActive); spvs[_spvId].isActive = false;` in `SPVFactory.sol:96`.

---

## 3. Inferred (Cross-Contract)

#### x-1
- **Category**: Temporal / Integration
- **Property**: `PermissionedDEX` order fulfillment assumes `ComplianceModule` hooks will not revert during `safeTransferFrom`.
- **On-chain**: Yes (Reverts atomically if compliance fails).
- **Caller side**: `PermissionedDEX.fillOrder()` execution.
- **Callee side**: `CreditToken._beforeTokenTransfer()` → `ComplianceModule.canTransfer()`.

---

## 4. Economic

*(No explicit economic or mathematical bonding curves exist; pricing is handled via limit order overlap in the DEX).*
