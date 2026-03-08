// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {RWAFactory} from "../src/RWAFactory.sol";
import {RWAToken} from "../src/tokens/RWAToken.sol";
import {Marketplace} from "../src/Marketplace.sol";
import {RoyaltyRegistry} from "../src/RoyaltyRegistry.sol";
import {IMarketplace} from "../src/interfaces/IMarketplace.sol";
import {IRWA} from "../src/interfaces/IRWA.sol";

/**
 * @title Integration Tests
 * @notice End-to-end tests for the complete ArcRWA ecosystem
 */
contract IntegrationTest is Test {
    RWAFactory public factory;
    Marketplace public marketplace;
    RoyaltyRegistry public royaltyRegistry;
    
    address public owner = address(this);
    address public creator = address(0x1);
    address public buyer1 = address(0x2);
    address public buyer2 = address(0x3);
    address public verifier = address(0x4);
    address public feeRecipient = address(0x5);
    
    uint256 public constant INITIAL_BALANCE = 1000 ether; // 1000 USDC
    uint256 public constant PLATFORM_FEE = 250; // 2.5%
    uint256 public constant ROYALTY_FEE = 500; // 5%
    
    event CollectionCreated(address indexed collection, address indexed owner, string name, string symbol);
    event AssetMinted(address indexed collection, uint256 indexed tokenId, address indexed to, string tokenURI);
    event Listed(uint256 indexed listingId, address indexed nft, address indexed seller, uint256 price, uint256 endTime, IMarketplace.ListingType listingType);
    event Sale(uint256 indexed listingId, address indexed buyer, address indexed seller, uint256 price, uint256 royalty);

    function setUp() public {
        // Deploy contracts
        royaltyRegistry = new RoyaltyRegistry();
        marketplace = new Marketplace(feeRecipient, PLATFORM_FEE);
        factory = new RWAFactory();
        
        // Fund accounts (USDC as native token)
        vm.deal(creator, INITIAL_BALANCE);
        vm.deal(buyer1, INITIAL_BALANCE);
        vm.deal(buyer2, INITIAL_BALANCE);
    }

    // ============================================
    // Full Flow Tests
    // ============================================

    function test_FullFlow_MintListBuy() public {
        // 1. Create collection
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Real Estate Portfolio", "REP");
        RWAToken token = RWAToken(collection);
        
        // 2. Mint asset
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmAssetMetadata",
            "Downtown Office Building",
            "Premium office space in city center",
            "real_estate",
            "ipfs://QmLegalDocs",
            500_000_000000 // $500,000 valuation
        );
        
        assertEq(token.ownerOf(tokenId), creator);
        
        // 3. Set royalty
        royaltyRegistry.setDefaultRoyalty(collection, creator, uint96(ROYALTY_FEE));
        
        // 4. Approve and list
        token.approve(address(marketplace), tokenId);
        
        uint256 listingPrice = 100 ether; // 100 USDC
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            listingPrice,
            0, // No duration for fixed price
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        vm.stopPrank();
        
        // 5. Buyer purchases
        vm.startPrank(buyer1);
        
        uint256 buyerBalanceBefore = buyer1.balance;
        uint256 creatorBalanceBefore = creator.balance;
        uint256 feeRecipientBalanceBefore = feeRecipient.balance;
        
        marketplace.buyNow{value: listingPrice}(listingId);
        
        vm.stopPrank();
        
        // 6. Verify ownership transfer
        assertEq(token.ownerOf(tokenId), buyer1);
        
        // 7. Verify payments
        uint256 platformFee = (listingPrice * PLATFORM_FEE) / 10000;
        uint256 royalty = (listingPrice * ROYALTY_FEE) / 10000;
        uint256 sellerProceeds = listingPrice - platformFee - royalty;
        
        assertEq(buyer1.balance, buyerBalanceBefore - listingPrice);
        assertEq(creator.balance, creatorBalanceBefore + sellerProceeds + royalty); // Creator gets proceeds + royalty
        assertEq(feeRecipient.balance, feeRecipientBalanceBefore + platformFee);
    }

    function test_FullFlow_AuctionWithMultipleBids() public {
        // 1. Create and mint
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Art Collection", "ART");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmArtMetadata",
            "Digital Masterpiece",
            "Rare digital artwork",
            "art",
            "ipfs://QmCertificate",
            50_000_000000 // $50,000 valuation
        );
        
        // 2. Set royalty and list auction
        royaltyRegistry.setDefaultRoyalty(collection, creator, uint96(ROYALTY_FEE));
        token.approve(address(marketplace), tokenId);
        
        uint256 reservePrice = 10 ether;
        uint256 auctionDuration = 1 days;
        uint256 minBidIncrement = 1 ether;
        
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            reservePrice,
            auctionDuration,
            IMarketplace.ListingType.Auction,
            minBidIncrement
        );
        
        vm.stopPrank();
        
        // 3. Buyer1 places first bid
        vm.prank(buyer1);
        marketplace.placeBid{value: reservePrice}(listingId, reservePrice);
        
        // 4. Buyer2 outbids
        vm.prank(buyer2);
        marketplace.placeBid{value: reservePrice + 2 ether}(listingId, reservePrice + 2 ether);
        
        // 5. Buyer1 bids again
        vm.prank(buyer1);
        marketplace.placeBid{value: reservePrice + 5 ether}(listingId, reservePrice + 5 ether);
        
        // 6. Fast forward past auction end
        vm.warp(block.timestamp + auctionDuration + 1);
        
        // 7. Record balances before settlement
        uint256 creatorBalanceBefore = creator.balance;
        uint256 feeRecipientBalanceBefore = feeRecipient.balance;
        uint256 winningBid = reservePrice + 5 ether;
        
        // 8. Settle auction
        marketplace.settleAuction(listingId);
        
        // 9. Verify winner gets NFT
        assertEq(token.ownerOf(tokenId), buyer1);
        
        // 10. Verify payments
        uint256 platformFee = (winningBid * PLATFORM_FEE) / 10000;
        uint256 royalty = (winningBid * ROYALTY_FEE) / 10000;
        uint256 sellerProceeds = winningBid - platformFee - royalty;
        
        assertEq(creator.balance, creatorBalanceBefore + sellerProceeds + royalty);
        assertEq(feeRecipient.balance, feeRecipientBalanceBefore + platformFee);
    }

    function test_FullFlow_BatchMintAndList() public {
        vm.startPrank(creator);
        
        // 1. Create collection
        address collection = factory.createCollection("Commodity Tokens", "COMM");
        RWAToken token = RWAToken(collection);
        
        // 2. Prepare batch mint data
        string[] memory tokenURIs = new string[](3);
        tokenURIs[0] = "ipfs://QmGold";
        tokenURIs[1] = "ipfs://QmSilver";
        tokenURIs[2] = "ipfs://QmPlatinum";
        
        string[] memory names = new string[](3);
        names[0] = "Gold Bar #1";
        names[1] = "Silver Ingot #1";
        names[2] = "Platinum Bar #1";
        
        string[] memory descriptions = new string[](3);
        descriptions[0] = "1kg Gold Bar";
        descriptions[1] = "10kg Silver Ingot";
        descriptions[2] = "500g Platinum Bar";
        
        string[] memory assetTypes = new string[](3);
        assetTypes[0] = "commodity";
        assetTypes[1] = "commodity";
        assetTypes[2] = "commodity";
        
        string[] memory documentURIs = new string[](3);
        documentURIs[0] = "ipfs://QmGoldCert";
        documentURIs[1] = "ipfs://QmSilverCert";
        documentURIs[2] = "ipfs://QmPlatinumCert";
        
        uint256[] memory valuations = new uint256[](3);
        valuations[0] = 60_000_000000;  // $60,000
        valuations[1] = 8_000_000000;   // $8,000
        valuations[2] = 15_000_000000;  // $15,000
        
        // 3. Batch mint
        uint256[] memory tokenIds = factory.batchMintAssets(
            collection,
            tokenURIs,
            names,
            descriptions,
            assetTypes,
            documentURIs,
            valuations
        );
        
        assertEq(tokenIds.length, 3);
        
        // 4. List all assets
        royaltyRegistry.setDefaultRoyalty(collection, creator, uint96(ROYALTY_FEE));
        
        uint256[] memory prices = new uint256[](3);
        prices[0] = 50 ether;
        prices[1] = 7 ether;
        prices[2] = 12 ether;
        
        for (uint256 i = 0; i < tokenIds.length; i++) {
            token.approve(address(marketplace), tokenIds[i]);
            marketplace.createListing(
                collection,
                tokenIds[i],
                prices[i],
                0,
                IMarketplace.ListingType.FixedPrice,
                0
            );
        }
        
        vm.stopPrank();
        
        // 5. Different buyers purchase different items
        vm.prank(buyer1);
        marketplace.buyNow{value: prices[0]}(0); // Gold
        
        vm.prank(buyer2);
        marketplace.buyNow{value: prices[1]}(1); // Silver
        
        // 6. Verify ownerships
        assertEq(token.ownerOf(tokenIds[0]), buyer1);
        assertEq(token.ownerOf(tokenIds[1]), buyer2);
        assertEq(token.ownerOf(tokenIds[2]), creator); // Still owned by creator
    }

    function test_FullFlow_VerificationAffectsListing() public {
        vm.startPrank(creator);
        
        // 1. Create and mint
        address collection = factory.createCollection("Verified Assets", "VASST");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmAsset",
            "Verified Property",
            "Property pending verification",
            "real_estate",
            "ipfs://QmDocs",
            100_000_000000
        );
        
        vm.stopPrank();
        
        // 2. Verify asset is not verified initially
        IRWA.AssetMetadata memory metadata = token.getAssetMetadata(tokenId);
        assertFalse(metadata.isVerified);
        
        // 3. Add verifier and verify asset
        token.setVerifier(verifier, true);
        
        vm.prank(verifier);
        token.verifyAsset(tokenId);
        
        // 4. Check verification
        metadata = token.getAssetMetadata(tokenId);
        assertTrue(metadata.isVerified);
    }

    function test_FullFlow_SecondaryMarketRoyalties() public {
        // 1. Initial sale
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Royalty Test", "ROY");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmTest",
            "Test Asset",
            "Testing royalties",
            "other",
            "ipfs://QmDocs",
            10_000_000000
        );
        
        royaltyRegistry.setDefaultRoyalty(collection, creator, uint96(ROYALTY_FEE));
        token.approve(address(marketplace), tokenId);
        
        uint256 primaryPrice = 10 ether;
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            primaryPrice,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        vm.stopPrank();
        
        // 2. First buyer purchases
        vm.prank(buyer1);
        marketplace.buyNow{value: primaryPrice}(listingId);
        
        // 3. First buyer lists for secondary sale
        vm.startPrank(buyer1);
        token.approve(address(marketplace), tokenId);
        
        uint256 secondaryPrice = 20 ether;
        uint256 secondaryListingId = marketplace.createListing(
            collection,
            tokenId,
            secondaryPrice,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        vm.stopPrank();
        
        // 4. Track creator balance before secondary sale
        uint256 creatorBalanceBefore = creator.balance;
        
        // 5. Second buyer purchases
        vm.prank(buyer2);
        marketplace.buyNow{value: secondaryPrice}(secondaryListingId);
        
        // 6. Verify creator received royalty from secondary sale
        uint256 expectedRoyalty = (secondaryPrice * ROYALTY_FEE) / 10000;
        assertEq(creator.balance, creatorBalanceBefore + expectedRoyalty);
        
        // 7. Verify final ownership
        assertEq(token.ownerOf(tokenId), buyer2);
    }

    function test_FullFlow_AuctionAntiSnipingExtension() public {
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Snipe Test", "SNIPE");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmSnipe",
            "Anti-Snipe Asset",
            "Testing anti-sniping",
            "art",
            "ipfs://QmDocs",
            5_000_000000
        );
        
        token.approve(address(marketplace), tokenId);
        
        uint256 auctionDuration = 1 hours;
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            5 ether,
            auctionDuration,
            IMarketplace.ListingType.Auction,
            0.5 ether
        );
        
        vm.stopPrank();
        
        // Get initial end time
        IMarketplace.Listing memory listing = marketplace.getListing(listingId);
        uint256 initialEndTime = listing.endTime;
        
        // Move to last 10 minutes of auction
        vm.warp(initialEndTime - 5 minutes);
        
        // Place bid in last 10 minutes (should extend)
        vm.prank(buyer1);
        marketplace.placeBid{value: 5 ether}(listingId, 5 ether);
        
        // Check if auction was extended
        listing = marketplace.getListing(listingId);
        assertGt(listing.endTime, initialEndTime, "Auction should be extended");
    }

    // ============================================
    // Edge Case Tests
    // ============================================

    function test_CannotBuyOwnListing() public {
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Self Buy Test", "SBT");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmSelf",
            "Self Asset",
            "Cannot buy own asset",
            "other",
            "ipfs://QmDocs",
            1_000_000000
        );
        
        token.approve(address(marketplace), tokenId);
        
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            5 ether,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        vm.expectRevert(); // Should revert when trying to buy own listing
        marketplace.buyNow{value: 5 ether}(listingId);
        
        vm.stopPrank();
    }

    function test_CannotBidAfterAuctionEnds() public {
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Late Bid Test", "LBT");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmLate",
            "Late Bid Asset",
            "Cannot bid after end",
            "other",
            "ipfs://QmDocs",
            1_000_000000
        );
        
        token.approve(address(marketplace), tokenId);
        
        uint256 listingId = marketplace.createListing(
            collection,
            tokenId,
            1 ether,
            1 hours,
            IMarketplace.ListingType.Auction,
            0.1 ether
        );
        
        vm.stopPrank();
        
        // Warp past auction end
        vm.warp(block.timestamp + 2 hours);
        
        // Try to bid after auction ended
        vm.prank(buyer1);
        vm.expectRevert();
        marketplace.placeBid{value: 1 ether}(listingId, 1 ether);
    }

    function test_CancelledListingCanBeRelisted() public {
        vm.startPrank(creator);
        
        address collection = factory.createCollection("Relist Test", "RLT");
        RWAToken token = RWAToken(collection);
        
        uint256 tokenId = factory.mintAsset(
            collection,
            "ipfs://QmRelist",
            "Relist Asset",
            "Can be relisted",
            "other",
            "ipfs://QmDocs",
            1_000_000000
        );
        
        token.approve(address(marketplace), tokenId);
        
        // First listing
        uint256 listingId1 = marketplace.createListing(
            collection,
            tokenId,
            5 ether,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        // Cancel
        marketplace.cancelListing(listingId1);
        
        // Verify cancelled
        IMarketplace.Listing memory listing1 = marketplace.getListing(listingId1);
        assertEq(uint256(listing1.status), uint256(IMarketplace.ListingStatus.Cancelled));
        
        // Relist at new price
        token.approve(address(marketplace), tokenId);
        uint256 listingId2 = marketplace.createListing(
            collection,
            tokenId,
            7 ether,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        // Verify new listing is active
        IMarketplace.Listing memory listing2 = marketplace.getListing(listingId2);
        assertEq(uint256(listing2.status), uint256(IMarketplace.ListingStatus.Active));
        
        vm.stopPrank();
    }
}
