// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Test.sol";
import "../src/Marketplace.sol";
import "../src/RWAFactory.sol";
import "../src/RoyaltyRegistry.sol";
import "../src/tokens/RWAToken.sol";

contract MarketplaceTest is Test {
    Marketplace public marketplace;
    RWAFactory public factory;
    RoyaltyRegistry public royaltyRegistry;
    RWAToken public rwaToken;
    
    address public owner;
    address public seller;
    address public buyer;
    address public bidder1;
    address public bidder2;
    address public feeRecipient;
    
    uint256 public constant PLATFORM_FEE_BPS = 250; // 2.5%
    uint256 public constant LISTING_PRICE = 100 ether; // 100 USDC
    
    event Listed(
        uint256 indexed listingId,
        address indexed seller,
        address indexed nftContract,
        uint256 tokenId,
        uint256 price,
        IMarketplace.ListingType listingType
    );
    
    event Sale(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 royaltyPaid
    );

    function setUp() public {
        owner = address(this);
        seller = makeAddr("seller");
        buyer = makeAddr("buyer");
        bidder1 = makeAddr("bidder1");
        bidder2 = makeAddr("bidder2");
        feeRecipient = makeAddr("feeRecipient");
        
        // Deploy contracts
        factory = new RWAFactory();
        royaltyRegistry = new RoyaltyRegistry();
        marketplace = new Marketplace(feeRecipient, PLATFORM_FEE_BPS);
        
        // Configure
        marketplace.setRoyaltyRegistry(address(royaltyRegistry));
        factory.setDefaultMarketplace(address(marketplace));
        
        // Create collection and mint token
        vm.startPrank(seller);
        address collection = factory.createCollection("Test RWA", "TRWA");
        rwaToken = RWAToken(collection);
        
        factory.mintAsset(
            collection,
            "ipfs://token0",
            "Test Asset",
            "A test real world asset",
            "real_estate",
            "ipfs://docs",
            100_000_000000 // $100k
        );
        vm.stopPrank();
        
        // Fund accounts
        vm.deal(seller, 1000 ether);
        vm.deal(buyer, 1000 ether);
        vm.deal(bidder1, 1000 ether);
        vm.deal(bidder2, 1000 ether);
    }

    // ============ Fixed Price Listing Tests ============
    
    function test_CreateFixedPriceListing() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0, // No duration for fixed price
            IMarketplace.ListingType.FixedPrice,
            0
        );
        vm.stopPrank();
        
        IMarketplace.Listing memory listing = marketplace.getListing(listingId);
        assertEq(listing.seller, seller);
        assertEq(listing.price, LISTING_PRICE);
        assertEq(uint8(listing.listingType), uint8(IMarketplace.ListingType.FixedPrice));
        assertEq(uint8(listing.status), uint8(IMarketplace.ListingStatus.Active));
    }

    function test_BuyNow() public {
        // Create listing
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        vm.stopPrank();
        
        uint256 sellerBalanceBefore = seller.balance;
        uint256 feeRecipientBalanceBefore = feeRecipient.balance;
        
        // Buy
        vm.prank(buyer);
        marketplace.buyNow{value: LISTING_PRICE}(listingId);
        
        // Verify ownership transferred
        assertEq(rwaToken.ownerOf(0), buyer);
        
        // Verify payments
        uint256 platformFee = (LISTING_PRICE * PLATFORM_FEE_BPS) / 10000;
        assertEq(feeRecipient.balance, feeRecipientBalanceBefore + platformFee);
        assertEq(seller.balance, sellerBalanceBefore + LISTING_PRICE - platformFee);
        
        // Verify listing status
        IMarketplace.Listing memory listing = marketplace.getListing(listingId);
        assertEq(uint8(listing.status), uint8(IMarketplace.ListingStatus.Sold));
    }

    function test_RevertWhen_InsufficientPayment() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        vm.stopPrank();
        
        vm.prank(buyer);
        vm.expectRevert(Marketplace.InsufficientPayment.selector);
        marketplace.buyNow{value: LISTING_PRICE - 1}(listingId);
    }

    // ============ Auction Tests ============
    
    function test_CreateAuctionListing() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,    // Reserve price
            1 days,           // Duration
            IMarketplace.ListingType.Auction,
            1 ether           // Min bid increment
        );
        vm.stopPrank();
        
        IMarketplace.Listing memory listing = marketplace.getListing(listingId);
        assertEq(uint8(listing.listingType), uint8(IMarketplace.ListingType.Auction));
        assertEq(listing.minBidIncrement, 1 ether);
        assertGt(listing.endTime, block.timestamp);
    }

    function test_PlaceBid() public {
        // Create auction
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            1 days,
            IMarketplace.ListingType.Auction,
            1 ether
        );
        vm.stopPrank();
        
        // Place first bid (must meet reserve)
        vm.prank(bidder1);
        marketplace.placeBid{value: LISTING_PRICE}(listingId, LISTING_PRICE);
        
        IMarketplace.Bid memory bid = marketplace.getHighestBid(listingId);
        assertEq(bid.bidder, bidder1);
        assertEq(bid.amount, LISTING_PRICE);
    }

    function test_OutbidAndWithdraw() public {
        // Create auction
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            1 days,
            IMarketplace.ListingType.Auction,
            1 ether
        );
        vm.stopPrank();
        
        // First bid
        vm.prank(bidder1);
        marketplace.placeBid{value: LISTING_PRICE}(listingId, LISTING_PRICE);
        
        // Second higher bid
        uint256 higherBid = LISTING_PRICE + 10 ether;
        vm.prank(bidder2);
        marketplace.placeBid{value: higherBid}(listingId, higherBid);
        
        // Verify bidder1 can withdraw
        assertEq(marketplace.getPendingWithdrawal(listingId, bidder1), LISTING_PRICE);
        
        uint256 bidder1BalanceBefore = bidder1.balance;
        vm.prank(bidder1);
        marketplace.withdrawBid(listingId);
        assertEq(bidder1.balance, bidder1BalanceBefore + LISTING_PRICE);
    }

    function test_SettleAuction() public {
        // Create auction
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            1 days,
            IMarketplace.ListingType.Auction,
            1 ether
        );
        vm.stopPrank();
        
        // Place bid
        uint256 winningBid = LISTING_PRICE + 50 ether;
        vm.prank(bidder1);
        marketplace.placeBid{value: winningBid}(listingId, winningBid);
        
        // Fast forward past auction end
        vm.warp(block.timestamp + 1 days + 1);
        
        uint256 sellerBalanceBefore = seller.balance;
        
        // Settle
        marketplace.settleAuction(listingId);
        
        // Verify
        assertEq(rwaToken.ownerOf(0), bidder1);
        
        uint256 platformFee = (winningBid * PLATFORM_FEE_BPS) / 10000;
        assertEq(seller.balance, sellerBalanceBefore + winningBid - platformFee);
    }

    function test_AuctionExtension() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            1 hours,  // Short auction
            IMarketplace.ListingType.Auction,
            1 ether
        );
        vm.stopPrank();
        
        IMarketplace.Listing memory listingBefore = marketplace.getListing(listingId);
        uint256 originalEndTime = listingBefore.endTime;
        
        // Warp to 5 minutes before end
        vm.warp(originalEndTime - 5 minutes);
        
        // Place bid
        vm.prank(bidder1);
        marketplace.placeBid{value: LISTING_PRICE}(listingId, LISTING_PRICE);
        
        // Check extension
        IMarketplace.Listing memory listingAfter = marketplace.getListing(listingId);
        assertGt(listingAfter.endTime, originalEndTime);
    }

    function test_RevertWhen_BidTooLow() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            1 days,
            IMarketplace.ListingType.Auction,
            1 ether
        );
        vm.stopPrank();
        
        // Try to bid below reserve
        vm.prank(bidder1);
        vm.expectRevert(Marketplace.BidTooLow.selector);
        marketplace.placeBid{value: LISTING_PRICE - 1}(listingId, LISTING_PRICE - 1);
    }

    // ============ Cancellation Tests ============
    
    function test_CancelListing() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        
        marketplace.cancelListing(listingId);
        vm.stopPrank();
        
        // NFT returned to seller
        assertEq(rwaToken.ownerOf(0), seller);
        
        IMarketplace.Listing memory listing = marketplace.getListing(listingId);
        assertEq(uint8(listing.status), uint8(IMarketplace.ListingStatus.Cancelled));
    }

    function test_RevertWhen_NonSellerCancels() public {
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        vm.stopPrank();
        
        vm.prank(buyer);
        vm.expectRevert(Marketplace.NotListingSeller.selector);
        marketplace.cancelListing(listingId);
    }

    // ============ Royalty Tests ============
    
    function test_SaleWithRoyalties() public {
        // Set up royalty
        address royaltyReceiver = makeAddr("creator");
        royaltyRegistry.setDefaultRoyalty(address(rwaToken), royaltyReceiver, 500); // 5%
        
        // Create listing
        vm.startPrank(seller);
        rwaToken.approve(address(marketplace), 0);
        uint256 listingId = marketplace.createListing(
            address(rwaToken),
            0,
            LISTING_PRICE,
            0,
            IMarketplace.ListingType.FixedPrice,
            0
        );
        vm.stopPrank();
        
        uint256 royaltyReceiverBefore = royaltyReceiver.balance;
        
        // Buy
        vm.prank(buyer);
        marketplace.buyNow{value: LISTING_PRICE}(listingId);
        
        // Verify royalty paid
        uint256 expectedRoyalty = (LISTING_PRICE * 500) / 10000;
        assertEq(royaltyReceiver.balance, royaltyReceiverBefore + expectedRoyalty);
    }
}
