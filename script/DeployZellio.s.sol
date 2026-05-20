// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/IdentityRegistry.sol";
import "../src/ComplianceModule.sol";
import "../src/CreditToken.sol";
import "../src/SPVFactory.sol";
import "../src/YieldDistributor.sol";
import "../src/PermissionedDEX.sol";

/**
 * @title DeployZellio
 * @notice Full deployment script for the Zellio RWA protocol suite.
 *         Deploys: IdentityRegistry → ComplianceModule → SPVFactory → PermissionedDEX → YieldDistributor
 */
contract DeployZellio is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address usdcAddress = vm.envAddress("USDC_ADDRESS");

        vm.startBroadcast(deployerPrivateKey);

        // 1. Identity Registry
        IdentityRegistry registry = new IdentityRegistry();
        console.log("IdentityRegistry:", address(registry));

        // 2. Compliance Module
        ComplianceModule compliance = new ComplianceModule(address(registry));
        console.log("ComplianceModule:", address(compliance));

        // 3. SPV Factory
        SPVFactory factory = new SPVFactory(address(registry), address(compliance));
        console.log("SPVFactory:      ", address(factory));

        // 4. Permissioned DEX
        PermissionedDEX dex = new PermissionedDEX(address(registry), deployer);
        console.log("PermissionedDEX: ", address(dex));

        // 5. Yield Distributor
        YieldDistributor yieldDist = new YieldDistributor(usdcAddress);
        console.log("YieldDistributor:", address(yieldDist));

        // Block sanctioned countries (US, North Korea, Iran)
        compliance.blockCountry(840);  // US
        compliance.blockCountry(408);  // North Korea
        compliance.blockCountry(364);  // Iran

        vm.stopBroadcast();

        console.log("\n--- Zellio Protocol Deployed ---");
        console.log("Deployer:", deployer);
    }
}
