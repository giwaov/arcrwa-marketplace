// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Script.sol";
import "../src/HelloArc.sol";

/**
 * @title DeployHelloArc
 * @dev Deployment script for HelloArc contract on Arc Network Testnet
 * 
 * Usage:
 *   forge script script/DeployHelloArc.s.sol:DeployHelloArc \
 *     --rpc-url $ARC_TESTNET_RPC_URL \
 *     --private-key $PRIVATE_KEY \
 *     --broadcast
 */
contract DeployHelloArc is Script {
    function setUp() public {}

    function run() public {
        // Load private key from environment
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy the contract
        HelloArc helloArc = new HelloArc();
        
        console.log("HelloArc deployed to:", address(helloArc));
        console.log("Deployed by:", vm.addr(deployerPrivateKey));
        console.log("Chain ID:", block.chainid);
        
        vm.stopBroadcast();
    }
}
