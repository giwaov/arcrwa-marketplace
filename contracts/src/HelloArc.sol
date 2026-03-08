// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title HelloArc
 * @dev A simple contract to demonstrate deployment on Arc Network Testnet
 * @notice Arc uses USDC as native gas token - transactions are paid in USDC
 */
contract HelloArc {
    string private greeting;
    address public owner;
    
    // Events
    event GreetingChanged(address indexed sender, string oldGreeting, string newGreeting);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    // Errors
    error NotOwner();
    error EmptyGreeting();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /**
     * @dev Constructor sets the initial greeting and owner
     */
    constructor() {
        greeting = "Hello Arc Network!";
        owner = msg.sender;
    }

    /**
     * @dev Updates the greeting message
     * @param newGreeting The new greeting to set
     */
    function setGreeting(string memory newGreeting) public {
        if (bytes(newGreeting).length == 0) revert EmptyGreeting();
        
        string memory oldGreeting = greeting;
        greeting = newGreeting;
        
        emit GreetingChanged(msg.sender, oldGreeting, newGreeting);
    }

    /**
     * @dev Returns the current greeting
     * @return The current greeting string
     */
    function getGreeting() public view returns (string memory) {
        return greeting;
    }

    /**
     * @dev Transfers ownership to a new address
     * @param newOwner The address of the new owner
     */
    function transferOwnership(address newOwner) public onlyOwner {
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    /**
     * @dev Returns Arc Network info
     * @return chainId The chain ID (5042002 for Arc Testnet)
     * @return gasToken The native gas token symbol
     */
    function getNetworkInfo() public view returns (uint256 chainId, string memory gasToken) {
        return (block.chainid, "USDC");
    }
}
