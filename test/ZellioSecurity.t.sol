// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/IdentityRegistry.sol";
import "../src/ComplianceModule.sol";
import "../src/CreditToken.sol";
import "../src/SPVFactory.sol";
import "../src/YieldDistributor.sol";

/**
 * @title ZellioSecurityTest
 * @notice Fuzz and Invariant testing suite for identifying audit vulnerabilities
 *         Developed by BlitzProof.xyz
 */
contract ZellioSecurityTest is Test {
    IdentityRegistry public registry;
    ComplianceModule public compliance;
    CreditToken public token;
    SPVFactory public factory;

    address public admin = address(this);
    address public issuer = address(0x1);
    
    function setUp() public {
        registry = new IdentityRegistry();
        compliance = new ComplianceModule(address(registry));
        factory = new SPVFactory(address(registry), address(compliance));
        
        token = new CreditToken(
            "Test Token",
            "TEST",
            address(registry),
            address(compliance),
            "Test Asset",
            "US",
            block.timestamp + 365 days,
            1000
        );
        
        registry.registerIdentity(issuer, 840, IdentityRegistry.InvestorType.INSTITUTIONAL, 365 days);
        token.grantRole(token.ISSUER_ROLE(), issuer);
    }

    // [H-01] INVARIANT TEST: Verify SPV creator now receives DEFAULT_ADMIN_ROLE (post-fix)
    function test_FactoryGrantsAdminRole() public {
        vm.startPrank(issuer);
        (, address tokenAddr) = factory.createSPV(
            SPVFactory.CreateSPVParams("SPV", "Class", "TKN", "TKN", "US", block.timestamp, 100)
        );
        vm.stopPrank();

        CreditToken spvToken = CreditToken(tokenAddr);
        
        // Proof: Issuer now HAS admin role and CAN manage compliance
        assertTrue(spvToken.hasRole(spvToken.DEFAULT_ADMIN_ROLE(), issuer));
        assertFalse(spvToken.hasRole(spvToken.DEFAULT_ADMIN_ROLE(), address(factory)));

        // Issuer can successfully update compliance module
        vm.prank(issuer);
        spvToken.setComplianceModule(address(0x99));
        assertEq(address(spvToken.complianceModule()), address(0x99));
    }

    // [H-02] FUZZ TEST: Minting bypasses country and investor type checks
    function testFuzz_MintBypassesCompliance(address to, uint16 country) public {
        vm.assume(to != address(0));
        vm.assume(to != issuer);
        
        // Block the country entirely
        compliance.blockCountry(country);
        
        // Register the user (even though their country is blocked globally)
        registry.registerIdentity(to, country, IdentityRegistry.InvestorType.RETAIL, 365 days);
        
        // The compliance module would reject a standard transfer to them:
        vm.expectRevert("Receiver country blocked");
        compliance.canTransfer(address(token), issuer, to, 10e18);

        // However, the issuer can mint directly to them bypassing the check!
        vm.prank(issuer);
        token.mint(to, 100 * 1e18);
        
        assertEq(token.balanceOf(to), 100 * 1e18); // Proof of bypass
    }
    
    // [M-01] FUZZ TEST: Holding period bypass
    function testFuzz_HoldingPeriodBypass() public {
        address user = address(0x2);
        address receiver = address(0x3);
        registry.registerIdentity(user, 840, IdentityRegistry.InvestorType.INSTITUTIONAL, 1000 days);
        registry.registerIdentity(receiver, 840, IdentityRegistry.InvestorType.INSTITUTIONAL, 1000 days);
        
        compliance.setMinHoldingPeriod(address(token), 30 days);
        
        // Day 1: User receives initial tokens
        vm.prank(issuer);
        token.mint(user, 100 * 1e18);
        
        // Warp to Day 31 (Initial holding period passed)
        vm.warp(block.timestamp + 31 days);
        
        // Day 31: User purchases/receives MORE tokens
        vm.prank(issuer);
        token.mint(user, 50 * 1e18);
        
        // User immediately transfers the NEW tokens, bypassing the lockup
        vm.prank(user);
        token.transfer(receiver, 50 * 1e18);
        
        assertEq(token.balanceOf(receiver), 50 * 1e18); // Proof of bypass
    }
}
