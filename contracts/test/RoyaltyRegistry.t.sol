// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/RoyaltyRegistry.sol";
import "../src/RWAFactory.sol";
import "../src/tokens/RWAToken.sol";

contract RoyaltyRegistryTest is Test {
    RoyaltyRegistry public registry;
    RWAFactory public factory;
    RWAToken public rwaToken;
    
    address public owner;
    address public creator;
    address public buyer;
    
    function setUp() public {
        owner = address(this);
        creator = makeAddr("creator");
        buyer = makeAddr("buyer");
        
        registry = new RoyaltyRegistry();
        factory = new RWAFactory();
        
        // Create collection
        vm.prank(creator);
        address collection = factory.createCollection("Art", "ART");
        rwaToken = RWAToken(collection);
        
        // Mint token
        vm.prank(creator);
        factory.mintAsset(
            collection,
            "ipfs://art",
            "Artwork",
            "Beautiful art",
            "art",
            "ipfs://docs",
            10000_000000
        );
    }

    function test_SetDefaultRoyalty() public {
        vm.prank(creator);
        registry.setDefaultRoyalty(address(rwaToken), creator, 500); // 5%
        
        (address receiver, uint256 amount) = registry.getRoyaltyInfo(
            address(rwaToken),
            0,
            100 ether
        );
        
        assertEq(receiver, creator);
        assertEq(amount, 5 ether); // 5% of 100
    }

    function test_SetTokenRoyalty() public {
        address specialReceiver = makeAddr("special");
        
        vm.prank(creator);
        registry.setTokenRoyalty(address(rwaToken), 0, specialReceiver, 1000); // 10%
        
        (address receiver, uint256 amount) = registry.getRoyaltyInfo(
            address(rwaToken),
            0,
            100 ether
        );
        
        assertEq(receiver, specialReceiver);
        assertEq(amount, 10 ether); // 10% of 100
    }

    function test_TokenRoyaltyOverridesDefault() public {
        address defaultReceiver = makeAddr("default");
        address tokenReceiver = makeAddr("token");
        
        vm.startPrank(creator);
        registry.setDefaultRoyalty(address(rwaToken), defaultReceiver, 500);
        registry.setTokenRoyalty(address(rwaToken), 0, tokenReceiver, 750);
        vm.stopPrank();
        
        (address receiver, ) = registry.getRoyaltyInfo(address(rwaToken), 0, 100 ether);
        assertEq(receiver, tokenReceiver);
    }

    function test_RevertWhen_RoyaltyTooHigh() public {
        vm.prank(creator);
        vm.expectRevert(RoyaltyRegistry.RoyaltyTooHigh.selector);
        registry.setDefaultRoyalty(address(rwaToken), creator, 1001); // > 10%
    }

    function test_RevertWhen_NotAuthorized() public {
        vm.prank(buyer);
        vm.expectRevert(RoyaltyRegistry.NotAuthorized.selector);
        registry.setDefaultRoyalty(address(rwaToken), buyer, 500);
    }

    function test_BatchSetTokenRoyalties() public {
        // Mint more tokens
        vm.startPrank(creator);
        for (uint256 i = 1; i < 5; i++) {
            factory.mintAsset(
                address(rwaToken),
                "ipfs://art",
                "Art",
                "Desc",
                "art",
                "docs",
                1000_000000
            );
        }
        vm.stopPrank();
        
        uint256[] memory tokenIds = new uint256[](5);
        address[] memory receivers = new address[](5);
        uint96[] memory royalties = new uint96[](5);
        
        for (uint256 i = 0; i < 5; i++) {
            tokenIds[i] = i;
            receivers[i] = creator;
            royalties[i] = uint96(100 * (i + 1)); // 1%, 2%, 3%, 4%, 5%
        }
        
        vm.prank(creator);
        registry.batchSetTokenRoyalties(
            address(rwaToken),
            tokenIds,
            receivers,
            royalties
        );
        
        // Verify
        for (uint256 i = 0; i < 5; i++) {
            (, uint256 amount) = registry.getRoyaltyInfo(
                address(rwaToken),
                i,
                10000 ether
            );
            assertEq(amount, (i + 1) * 100 ether); // 1%, 2%, etc of 10000
        }
    }

    function test_CollectionAdmin() public {
        address admin = makeAddr("admin");
        
        registry.setCollectionAdmin(address(rwaToken), admin);
        
        vm.prank(admin);
        registry.setDefaultRoyalty(address(rwaToken), admin, 500);
        
        (address receiver, ) = registry.getRoyaltyInfo(address(rwaToken), 0, 100 ether);
        assertEq(receiver, admin);
    }
}
