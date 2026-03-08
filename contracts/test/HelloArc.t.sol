// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/HelloArc.sol";

contract HelloArcTest is Test {
    HelloArc public helloArc;
    address public owner;
    address public user;

    event GreetingChanged(address indexed sender, string oldGreeting, string newGreeting);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    function setUp() public {
        owner = address(this);
        user = makeAddr("user");
        helloArc = new HelloArc();
    }

    function test_InitialGreeting() public view {
        assertEq(helloArc.getGreeting(), "Hello Arc Network!");
    }

    function test_InitialOwner() public view {
        assertEq(helloArc.owner(), owner);
    }

    function test_SetGreeting() public {
        string memory newGreeting = "Building on Arc!";
        
        vm.expectEmit(true, true, true, true);
        emit GreetingChanged(owner, "Hello Arc Network!", newGreeting);
        
        helloArc.setGreeting(newGreeting);
        assertEq(helloArc.getGreeting(), newGreeting);
    }

    function test_SetGreeting_AsUser() public {
        vm.prank(user);
        helloArc.setGreeting("User greeting");
        assertEq(helloArc.getGreeting(), "User greeting");
    }

    function test_RevertWhen_EmptyGreeting() public {
        vm.expectRevert(HelloArc.EmptyGreeting.selector);
        helloArc.setGreeting("");
    }

    function test_TransferOwnership() public {
        vm.expectEmit(true, true, true, true);
        emit OwnershipTransferred(owner, user);
        
        helloArc.transferOwnership(user);
        assertEq(helloArc.owner(), user);
    }

    function test_RevertWhen_NotOwnerTransfers() public {
        vm.prank(user);
        vm.expectRevert(HelloArc.NotOwner.selector);
        helloArc.transferOwnership(user);
    }

    function test_GetNetworkInfo() public view {
        (uint256 chainId, string memory gasToken) = helloArc.getNetworkInfo();
        // In local tests, chainId will be 31337 (Anvil default)
        assertEq(chainId, block.chainid);
        assertEq(gasToken, "USDC");
    }

    function testFuzz_SetGreeting(string memory newGreeting) public {
        vm.assume(bytes(newGreeting).length > 0);
        helloArc.setGreeting(newGreeting);
        assertEq(helloArc.getGreeting(), newGreeting);
    }
}
