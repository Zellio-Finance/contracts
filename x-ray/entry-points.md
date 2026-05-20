# Protocol Entry Points

## Protocol Flow Paths

**SPV Lifecycle**
`SPVFactory.createSPV` (Admin) → `IdentityRegistry.registerIdentity` (Agent) → `CreditToken.mint` (Issuer) 

**DEX Trading**
`PermissionedDEX.placeOrder` (User) ◄── (Wait for Match) ◄── `PermissionedDEX.fillOrder` (User) → `ComplianceModule.canTransfer` → `CreditToken.transferFrom`

**Yield Distribution**
`YieldDistributor.scheduleDistribution` (Admin) → `YieldDistributor.distribute` (Admin) ◄── `YieldDistributor.claimYield` (User fallback)

---

## Permissionless Entry Points (User/Public)
Functions with no explicit access control modifier.

#### `ComplianceModule.recordTransfer`
- **Caller**: User / Contract
- **Parameters**: `address _to` (user-controlled)
- **Call chain**: None
- **State modified**: `firstReceivedAt[_to]`
- **Value flow**: none
- **Reentrancy guard**: No

#### `PermissionedDEX.cancelOrder`
- **Caller**: User
- **Parameters**: `uint256 _orderId` (user-controlled)
- **Call chain**: None
- **State modified**: `orders[_orderId].isActive`
- **Value flow**: none
- **Reentrancy guard**: No
- *Note: Internally verifies `msg.sender == order.trader`.*

#### `YieldDistributor.claimYield`
- **Caller**: User
- **Parameters**: `address _creditToken` (user-controlled)
- **Call chain**: → `ERC20.safeTransfer`
- **State modified**: `claimableYield[_creditToken][msg.sender]`
- **Value flow**: out (USDC)
- **Reentrancy guard**: No

---

## Role-Gated Entry Points
| Contract | Function | Role / Caller Restriction |
|----------|----------|---------------------------|
| `CreditToken` | `mint` | `ISSUER_ROLE` |
| `CreditToken` | `burn` | `ISSUER_ROLE` |
| `CreditToken` | `pause` | `AGENT_ROLE` |
| `CreditToken` | `unpause` | `AGENT_ROLE` |
| `CreditToken` | `forcedTransfer` | `AGENT_ROLE` |
| `IdentityRegistry` | `registerIdentity` | `AGENT_ROLE` |
| `IdentityRegistry` | `updateIdentity` | `AGENT_ROLE` |
| `IdentityRegistry` | `removeIdentity` | `AGENT_ROLE` |
| `PermissionedDEX` | `placeOrder` | `onlyVerified` (User) |
| `PermissionedDEX` | `fillOrder` | `onlyVerified` (User) |

---

## Admin-Only Entry Points
| Contract | Function | Admin Modifier |
|----------|----------|----------------|
| `ComplianceModule` | `blockJurisdiction` | `onlyOwner` |
| `ComplianceModule` | `unblockJurisdiction` | `onlyOwner` |
| `ComplianceModule` | `blockCountry` | `onlyOwner` |
| `ComplianceModule` | `unblockCountry` | `onlyOwner` |
| `ComplianceModule` | `setMinInvestorType` | `onlyOwner` |
| `ComplianceModule` | `setMaxHolders` | `onlyOwner` |
| `ComplianceModule` | `setMinHoldingPeriod` | `onlyOwner` |
| `CreditToken` | `setComplianceModule` | `DEFAULT_ADMIN_ROLE` |
| `CreditToken` | `setIdentityRegistry` | `DEFAULT_ADMIN_ROLE` |
| `PermissionedDEX` | `setFeeRecipient` | `onlyOwner` |
| `SPVFactory` | `createSPV` | NONE (Acts as deployer root) |
| `SPVFactory` | `deactivateSPV` | `onlyOwner` |
| `YieldDistributor`| `scheduleDistribution` | `onlyOwner` |
| `YieldDistributor`| `distribute` | `onlyOwner` |
| `YieldDistributor`| `allocateYield` | `onlyOwner` |
