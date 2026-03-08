// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/RWAFactory.sol";
import "../src/tokens/RWAToken.sol";

contract RWAFactoryTest is Test {
    RWAFactory public factory;
    
    address public owner;
    address public alice;
    address public bob;
    
    event CollectionCreated(
        address indexed collection,
        address indexed creator,
        string name,
        string symbol
    );
    
    event AssetMinted(
        address indexed collection,
        uint256 indexed tokenId,
        address indexed owner,
        string assetType
    );

    function setUp() public {
        owner = address(this);
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        
        factory = new RWAFactory();
        
        // Fund test accounts with USDC (native on Arc)
        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
    }

    // ============ Collection Creation Tests ============
    
    function test_CreateCollection() public {
        vm.prank(alice);
        address collection = factory.createCollection("Real Estate", "REST");
        
        assertTrue(factory.isCollection(collection));
        assertEq(factory.totalCollections(), 1);
        assertEq(RWAToken(collection).name(), "Real Estate");
        assertEq(RWAToken(collection).symbol(), "REST");
        assertEq(RWAToken(collection).owner(), alice);
    }

    function test_CreateCollection_EmitsEvent() public {
        vm.prank(alice);
        
        // We can't predict exact address, so just check event is emitted
        vm.expectEmit(false, true, true, true);
        emit CollectionCreated(address(0), alice, "Art", "ART");
        
        factory.createCollection("Art", "ART");
    }

    function test_RevertWhen_EmptyName() public {
        vm.prank(alice);
        vm.expectRevert(RWAFactory.EmptyName.selector);
        factory.createCollection("", "SYM");
    }

    function test_RevertWhen_EmptySymbol() public {
        vm.prank(alice);
        vm.expectRevert(RWAFactory.EmptySymbol.selector);
        factory.createCollection("Name", "");
    }

    function test_GetUserCollections() public {
        vm.startPrank(alice);
        address col1 = factory.createCollection("Collection 1", "COL1");
        address col2 = factory.createCollection("Collection 2", "COL2");
        vm.stopPrank();
        
        address[] memory aliceCollections = factory.getUserCollections(alice);
        assertEq(aliceCollections.length, 2);
        assertEq(aliceCollections[0], col1);
        assertEq(aliceCollections[1], col2);
    }

    // ============ Minting Tests ============
    
    function test_MintAsset() public {
        vm.prank(alice);
        address collection = factory.createCollection("Real Estate", "REST");
        
        vm.prank(alice);
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://metadata",
            "Downtown Apartment",
            "Luxury apartment in city center",
            "real_estate",
            "ipfs://documents",
            500_000_000_000 // $500,000 (6 decimals)
        );
        
        assertEq(tokenId, 0);
        assertEq(RWAToken(collection).ownerOf(tokenId), alice);
        
        IRWA.AssetMetadata memory metadata = RWAToken(collection).getAssetMetadata(tokenId);
        assertEq(metadata.name, "Downtown Apartment");
        assertEq(metadata.assetType, "real_estate");
        assertEq(metadata.valuationUSD, 500_000_000_000);
        assertEq(metadata.originalOwner, alice);
        assertFalse(metadata.isVerified);
    }

    function test_RevertWhen_MintToInvalidCollection() public {
        vm.prank(alice);
        vm.expectRevert(RWAFactory.CollectionDoesNotExist.selector);
        factory.mintAsset(
            address(0x1234),
            "ipfs://metadata",
            "Asset",
            "Description",
            "type",
            "ipfs://docs",
            1000
        );
    }

    function test_BatchMintAssets() public {
        vm.prank(alice);
        address collection = factory.createCollection("Art", "ART");
        
        string[] memory uris = new string[](3);
        string[] memory names = new string[](3);
        string[] memory descriptions = new string[](3);
        string[] memory types = new string[](3);
        string[] memory docs = new string[](3);
        uint256[] memory valuations = new uint256[](3);
        
        for (uint256 i = 0; i < 3; i++) {
            uris[i] = "ipfs://meta";
            names[i] = string.concat("Art #", vm.toString(i));
            descriptions[i] = "Beautiful artwork";
            types[i] = "art";
            docs[i] = "ipfs://doc";
            valuations[i] = (i + 1) * 10000_000000; // $10k, $20k, $30k
        }
        
        vm.prank(alice);
        uint256[] memory tokenIds = factory.batchMintAssets(
            collection,
            uris,
            names,
            descriptions,
            types,
            docs,
            valuations
        );
        
        assertEq(tokenIds.length, 3);
        assertEq(RWAToken(collection).balanceOf(alice), 3);
    }

    // ============ Admin Tests ============
    
    function test_SetMintingFee() public {
        uint256 newFee = 1_000000; // 1 USDC
        factory.setMintingFee(newFee);
        assertEq(factory.mintingFee(), newFee);
    }

    function test_SetDefaultMarketplace() public {
        address marketplace = makeAddr("marketplace");
        factory.setDefaultMarketplace(marketplace);
        assertEq(factory.defaultMarketplace(), marketplace);
    }

    function test_RevertWhen_NonOwnerSetsMarketplace() public {
        vm.prank(alice);
        vm.expectRevert();
        factory.setDefaultMarketplace(makeAddr("marketplace"));
    }

    // ============ Fee Collection Tests ============
    
    function test_CollectMintingFees() public {
        factory.setMintingFee(1 ether); // 1 USDC
        
        vm.prank(alice);
        address collection = factory.createCollection("Test", "TST");
        
        vm.prank(alice);
        factory.mintAsset{value: 1 ether}(
            collection,
            "uri",
            "Name",
            "Desc",
            "type",
            "docs",
            1000
        );
        
        assertEq(address(factory).balance, 1 ether);
        
        uint256 ownerBalanceBefore = owner.balance;
        factory.withdrawFees();
        assertEq(owner.balance, ownerBalanceBefore + 1 ether);
    }
}
