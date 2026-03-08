// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Script.sol";
import "../src/RWAFactory.sol";
import "../src/Marketplace.sol";
import "../src/RoyaltyRegistry.sol";

/**
 * @title DeployArcRWA
 * @author @0xGiwax
 * @dev Full deployment script for ArcRWA Marketplace on Arc Network Testnet
 * 
 * Usage:
 *   source .env
 *   forge script script/DeployArcRWA.s.sol:DeployArcRWA \
 *     --rpc-url $ARC_TESTNET_RPC_URL \
 *     --private-key $PRIVATE_KEY \
 *     --broadcast \
 *     -vvvv
 */
contract DeployArcRWA is Script {
    // Configuration
    uint256 constant PLATFORM_FEE_BPS = 250; // 2.5%
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        console.log("=== ArcRWA Marketplace Deployment ===");
        console.log("Deployer:", deployer);
        console.log("Chain ID:", block.chainid);
        console.log("");

        vm.startBroadcast(deployerPrivateKey);

        // 1. Deploy RoyaltyRegistry
        RoyaltyRegistry royaltyRegistry = new RoyaltyRegistry();
        console.log("RoyaltyRegistry deployed to:", address(royaltyRegistry));

        // 2. Deploy Marketplace
        Marketplace marketplace = new Marketplace(deployer, PLATFORM_FEE_BPS);
        console.log("Marketplace deployed to:", address(marketplace));

        // 3. Deploy RWAFactory
        RWAFactory factory = new RWAFactory();
        console.log("RWAFactory deployed to:", address(factory));

        // 4. Configure contracts
        marketplace.setRoyaltyRegistry(address(royaltyRegistry));
        console.log("Marketplace configured with RoyaltyRegistry");

        factory.setDefaultMarketplace(address(marketplace));
        console.log("Factory configured with Marketplace");

        factory.setRoyaltyRegistry(address(royaltyRegistry));
        console.log("Factory configured with RoyaltyRegistry");

        vm.stopBroadcast();

        // Output summary
        console.log("");
        console.log("=== Deployment Summary ===");
        console.log("RoyaltyRegistry:", address(royaltyRegistry));
        console.log("Marketplace:", address(marketplace));
        console.log("RWAFactory:", address(factory));
        console.log("");
        console.log("Platform Fee: 250 bps (2.5%)");
        console.log("Fee Recipient:", deployer);
        console.log("");
        console.log("Add these to your .env:");
        console.log("ROYALTY_REGISTRY=", address(royaltyRegistry));
        console.log("MARKETPLACE=", address(marketplace));
        console.log("RWA_FACTORY=", address(factory));
    }
}

/**
 * @title CreateCollection
 * @dev Script to create a new RWA collection
 * 
 * Usage:
 *   forge script script/DeployArcRWA.s.sol:CreateCollection \
 *     --rpc-url $ARC_TESTNET_RPC_URL \
 *     --private-key $PRIVATE_KEY \
 *     --broadcast
 */
contract CreateCollection is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address factoryAddress = vm.envAddress("RWA_FACTORY");
        
        string memory name = vm.envOr("COLLECTION_NAME", string("ArcRWA Real Estate"));
        string memory symbol = vm.envOr("COLLECTION_SYMBOL", string("ARCRWA"));
        
        console.log("Creating collection...");
        console.log("Name:", name);
        console.log("Symbol:", symbol);
        
        vm.startBroadcast(deployerPrivateKey);
        
        RWAFactory factory = RWAFactory(payable(factoryAddress));
        address collection = factory.createCollection(name, symbol);
        
        vm.stopBroadcast();
        
        console.log("Collection deployed to:", collection);
    }
}

/**
 * @title MintAsset
 * @dev Script to mint a new RWA token
 * 
 * Usage:
 *   COLLECTION=0x... forge script script/DeployArcRWA.s.sol:MintAsset \
 *     --rpc-url $ARC_TESTNET_RPC_URL \
 *     --private-key $PRIVATE_KEY \
 *     --broadcast
 */
contract MintAsset is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address factoryAddress = vm.envAddress("RWA_FACTORY");
        address collection = vm.envAddress("COLLECTION");
        
        vm.startBroadcast(deployerPrivateKey);
        
        RWAFactory factory = RWAFactory(payable(factoryAddress));
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmExample...",           // tokenURI
            "Downtown Luxury Apartment",      // name
            "3BR apartment in city center with panoramic views", // description
            "real_estate",                    // assetType
            "ipfs://QmDocuments...",          // documentURI
            500_000_000000                    // $500,000 valuation (6 decimals)
        );
        
        vm.stopBroadcast();
        
        console.log("Minted token ID:");
        console.log(tokenId);
        console.log("In collection:");
        console.log(collection);
    }
}
