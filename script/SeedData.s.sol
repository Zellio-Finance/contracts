// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/IdentityRegistry.sol";
import "../src/SPVFactory.sol";
import "../src/CreditToken.sol";

contract SeedData is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        // Load addresses from env or hardcode from our known deployment
        address identityAddr = 0x89ae6135f71607b5a32Bd1a90D47445aC32220Ea;
        address factoryAddr = 0x2Ab62ef819e3570de099dec68A380E2afA0Bf812;

        IdentityRegistry registry = IdentityRegistry(identityAddr);
        SPVFactory factory = SPVFactory(factoryAddr);

        vm.startBroadcast(deployerPrivateKey);

        // 1. Verify the deployer (so we can hold tokens and trade)
        if (!registry.isVerified(deployer)) {
            registry.registerIdentity(deployer, 100, IdentityRegistry.InvestorType.ACCREDITED, 365 days);
            console.log("Verified deployer:", deployer);
        }

        // 2. Create a test SPV (NVIDIA Tokenized Equity)
        if (factory.spvCount() == 0) {
            (uint256 spvId, address tokenAddr) = factory.createSPV(
                SPVFactory.CreateSPVParams({
                    name: "NVIDIA Tokenized Equity",
                    assetClass: "Equity",
                    tokenName: "NVIDIA Tokenized",
                    tokenSymbol: "zNVDA",
                    jurisdiction: "US",
                    maturityDate: block.timestamp + 365 days,
                    targetAPY: 0
                })
            );
            console.log("Created zNVDA SPV. ID:", spvId, "Token:", tokenAddr);

            // Mint some zNVDA to deployer
            CreditToken(tokenAddr).mint(deployer, 1000 * 10**18);
            console.log("Minted 1000 zNVDA to deployer");

            // Create another SPV (Emerging Market Trade Finance)
            (uint256 spvId2, address tokenAddr2) = factory.createSPV(
                SPVFactory.CreateSPVParams({
                    name: "LATAM Trade Finance Pool",
                    assetClass: "Private Credit",
                    tokenName: "LATAM Trade Credit",
                    tokenSymbol: "LTC",
                    jurisdiction: "BR",
                    maturityDate: block.timestamp + 180 days,
                    targetAPY: 1450 // 14.5%
                })
            );
            console.log("Created LTC SPV. ID:", spvId2, "Token:", tokenAddr2);
            
            // Mint some LTC to deployer
            CreditToken(tokenAddr2).mint(deployer, 50000 * 10**18);
            console.log("Minted 50000 LTC to deployer");
        } else {
            console.log("SPVs already exist. Count:", factory.spvCount());
        }

        vm.stopBroadcast();
    }
}
