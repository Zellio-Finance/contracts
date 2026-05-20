// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/IdentityRegistry.sol";
import "../src/ComplianceModule.sol";
import "../src/CreditToken.sol";
import "../src/SPVFactory.sol";
import "../src/YieldDistributor.sol";
import "../src/PermissionedDEX.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// Mock USDC for testing
contract MockUSDC is ERC20 {
    constructor() ERC20("Mock USDC", "USDC") {
        _mint(msg.sender, 100_000_000 * 1e18);
    }
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract ZellioProtocolTest is Test {
    IdentityRegistry public registry;
    ComplianceModule public compliance;
    CreditToken public token;
    SPVFactory public factory;
    YieldDistributor public yieldDist;
    PermissionedDEX public dex;
    MockUSDC public usdc;

    address public admin = address(this);
    address public issuer = address(0x1);
    address public investorA = address(0x2);
    address public investorB = address(0x3);
    address public blockedUser = address(0x4);

    uint16 constant MY = 458;  // Malaysia
    uint16 constant PH = 608;  // Philippines
    uint16 constant US = 840;  // United States

    function setUp() public {
        // Deploy core contracts
        registry = new IdentityRegistry();
        compliance = new ComplianceModule(address(registry));
        usdc = new MockUSDC();

        // Deploy token
        token = new CreditToken(
            "Jakarta Trade Finance",
            "MCR-001",
            address(registry),
            address(compliance),
            "Jakarta Trade Finance Pool",
            "Indonesia",
            block.timestamp + 365 days,
            1250  // 12.50% APY
        );

        // Deploy other modules
        factory = new SPVFactory(address(registry), address(compliance));
        yieldDist = new YieldDistributor(address(usdc));
        dex = new PermissionedDEX(address(registry), admin);

        // Register identities
        registry.registerIdentity(issuer, MY, IdentityRegistry.InvestorType.INSTITUTIONAL, 365 days);
        registry.registerIdentity(investorA, MY, IdentityRegistry.InvestorType.ACCREDITED, 365 days);
        registry.registerIdentity(investorB, PH, IdentityRegistry.InvestorType.ACCREDITED, 365 days);
        registry.registerIdentity(blockedUser, US, IdentityRegistry.InvestorType.RETAIL, 365 days);

        // Block US
        compliance.blockCountry(US);

        // Set min investor type for token
        compliance.setMinInvestorType(address(token), IdentityRegistry.InvestorType.ACCREDITED);
    }

    // ── IdentityRegistry Tests ──

    function test_RegisterIdentity() public view {
        assertTrue(registry.isVerified(investorA));
        assertEq(registry.getCountry(investorA), MY);
        assertEq(uint8(registry.getInvestorType(investorA)), uint8(IdentityRegistry.InvestorType.ACCREDITED));
    }

    function test_RemoveIdentity() public {
        registry.removeIdentity(investorA);
        assertFalse(registry.isVerified(investorA));
    }

    function test_IdentityExpiry() public {
        vm.warp(block.timestamp + 366 days);
        assertFalse(registry.isVerified(investorA));
    }

    function test_RevertDuplicateRegistration() public {
        vm.expectRevert("Already registered");
        registry.registerIdentity(investorA, MY, IdentityRegistry.InvestorType.ACCREDITED, 365 days);
    }

    // ── ComplianceModule Tests ──

    function test_BlockedCountryTransfer() public {
        token.mint(investorA, 1000 * 1e18);

        vm.prank(investorA);
        vm.expectRevert("Receiver country blocked");
        token.transfer(blockedUser, 100 * 1e18);
    }

    function test_InvestorTypeRestriction() public {
        // Register a retail investor in non-blocked country
        address retail = address(0x5);
        registry.registerIdentity(retail, PH, IdentityRegistry.InvestorType.RETAIL, 365 days);

        token.mint(investorA, 1000 * 1e18);

        vm.prank(investorA);
        vm.expectRevert("Receiver investor type insufficient");
        token.transfer(retail, 100 * 1e18);
    }

    function test_ValidTransfer() public {
        token.mint(investorA, 1000 * 1e18);

        vm.prank(investorA);
        token.transfer(investorB, 500 * 1e18);

        assertEq(token.balanceOf(investorB), 500 * 1e18);
        assertEq(token.balanceOf(investorA), 500 * 1e18);
    }

    // ── CreditToken Tests ──

    function test_MintTokens() public {
        token.mint(investorA, 5000 * 1e18);
        assertEq(token.balanceOf(investorA), 5000 * 1e18);
        assertEq(token.totalIssuance(), 5000 * 1e18);
    }

    function test_BurnTokens() public {
        token.mint(investorA, 5000 * 1e18);
        token.burn(investorA, 2000 * 1e18);
        assertEq(token.balanceOf(investorA), 3000 * 1e18);
        assertEq(token.totalIssuance(), 3000 * 1e18);
    }

    function test_ForcedTransfer() public {
        token.mint(investorA, 1000 * 1e18);
        token.forcedTransfer(investorA, investorB, 500 * 1e18, "Regulatory freeze");
        assertEq(token.balanceOf(investorB), 500 * 1e18);
    }

    function test_PauseTransfers() public {
        token.mint(investorA, 1000 * 1e18);
        token.pause();

        vm.prank(investorA);
        vm.expectRevert("Pausable: paused");
        token.transfer(investorB, 100 * 1e18);
    }

    function test_AssetDetails() public view {
        (string memory name, string memory jurisdiction, uint256 maturity, uint256 apy, ) = token.getAssetDetails();
        assertEq(name, "Jakarta Trade Finance Pool");
        assertEq(jurisdiction, "Indonesia");
        assertTrue(maturity > block.timestamp);
        assertEq(apy, 1250);
    }

    // ── SPVFactory Tests ──

    function test_CreateSPV() public {
        SPVFactory.CreateSPVParams memory params = SPVFactory.CreateSPVParams({
            name: "Test SPV",
            assetClass: "Invoice Factoring",
            tokenName: "Test Credit",
            tokenSymbol: "TCR",
            jurisdiction: "Singapore",
            maturityDate: block.timestamp + 365 days,
            targetAPY: 1500
        });

        (uint256 spvId, address tokenAddr) = factory.createSPV(params);
        assertEq(spvId, 1);
        assertTrue(tokenAddr != address(0));

        SPVFactory.SPV memory spv = factory.getSPV(1);
        assertEq(spv.name, "Test SPV");
        assertEq(spv.issuer, admin);
        assertTrue(spv.active);
    }

    // ── YieldDistributor Tests ──

    function test_ScheduleAndDistribute() public {
        uint256 distId = yieldDist.scheduleDistribution(
            address(token),
            1000 * 1e18,
            block.timestamp + 1
        );

        address[] memory recipients = new address[](2);
        recipients[0] = investorA;
        recipients[1] = investorB;

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = 600 * 1e18;
        amounts[1] = 400 * 1e18;

        usdc.approve(address(yieldDist), 1000 * 1e18);
        vm.warp(block.timestamp + 2);

        yieldDist.distribute(distId, recipients, amounts);

        assertEq(usdc.balanceOf(investorA), 600 * 1e18);
        assertEq(usdc.balanceOf(investorB), 400 * 1e18);
    }

    function test_ClaimYield() public {
        usdc.approve(address(yieldDist), 500 * 1e18);
        yieldDist.allocateYield(investorA, address(token), 500 * 1e18);

        assertEq(yieldDist.getClaimableYield(address(token), investorA), 500 * 1e18);

        vm.prank(investorA);
        yieldDist.claimYield(address(token));

        assertEq(usdc.balanceOf(investorA), 500 * 1e18);
        assertEq(yieldDist.getClaimableYield(address(token), investorA), 0);
    }

    // ── PermissionedDEX Tests ──

    function test_DEX_PlaceAndFillOrder() public {
        // Setup: investorA has tokens, investorB has USDC
        token.mint(investorA, 100 * 1e18);
        usdc.mint(investorB, 200 * 1e18);

        // investorA places a SELL limit order: 50 tokens at 1.5 USDC each (75 USDC total)
        vm.startPrank(investorA);
        token.approve(address(dex), 50 * 1e18);
        uint256 orderId = dex.placeOrder(
            address(token),
            address(usdc),
            PermissionedDEX.OrderType.SELL,
            1.5 * 1e18,
            50 * 1e18
        );
        vm.stopPrank();

        // Ensure token balance hasn't left investorA (non-custodial)
        assertEq(token.balanceOf(investorA), 100 * 1e18);

        // investorB fills the order completely
        vm.startPrank(investorB);
        usdc.approve(address(dex), 75 * 1e18);
        dex.fillOrder(orderId, 50 * 1e18);
        vm.stopPrank();

        // Verification
        // 1. investorB should have 50 CreditTokens
        assertEq(token.balanceOf(investorB), 50 * 1e18);
        
        // 2. investorA should have 75 USDC minus 0.5% fee (0.375 USDC)
        uint256 fee = (75 * 1e18 * 50) / 10000;
        assertEq(usdc.balanceOf(investorA), 75 * 1e18 - fee);

        // 3. Admin (feeRecipient) should receive the fee (plus initial 100M minted)
        assertEq(usdc.balanceOf(admin), 100_000_000 * 1e18 + fee);
    }
}
