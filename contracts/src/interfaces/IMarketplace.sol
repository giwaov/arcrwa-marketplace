// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title IMarketplace
 * @dev Interface for ArcRWA Marketplace
 */
interface IMarketplace {
    /// @notice Listing types
    enum ListingType {
        FixedPrice,
        Auction
    }

    /// @notice Listing status
    enum ListingStatus {
        Active,
        Sold,
        Cancelled
    }

    /// @notice Listing structure
    struct Listing {
        uint256 listingId;
        address seller;
        address nftContract;
        uint256 tokenId;
        uint256 price;           // In USDC (6 decimals)
        uint256 minBidIncrement; // For auctions
        uint256 startTime;
        uint256 endTime;         // 0 for fixed price (no expiry)
        ListingType listingType;
        ListingStatus status;
    }

    /// @notice Bid structure
    struct Bid {
        address bidder;
        uint256 amount;
        uint256 timestamp;
    }

    // Events
    event Listed(
        uint256 indexed listingId,
        address indexed seller,
        address indexed nftContract,
        uint256 tokenId,
        uint256 price,
        ListingType listingType
    );

    event Sale(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        uint256 royaltyPaid
    );

    event BidPlaced(
        uint256 indexed listingId,
        address indexed bidder,
        uint256 amount
    );

    event ListingCancelled(uint256 indexed listingId);

    event AuctionSettled(
        uint256 indexed listingId,
        address indexed winner,
        uint256 finalPrice
    );

    // Functions
    function createListing(
        address nftContract,
        uint256 tokenId,
        uint256 price,
        uint256 duration,
        ListingType listingType,
        uint256 minBidIncrement
    ) external returns (uint256 listingId);

    function buyNow(uint256 listingId) external payable;
    function placeBid(uint256 listingId, uint256 amount) external payable;
    function settleAuction(uint256 listingId) external;
    function cancelListing(uint256 listingId) external;
    function getListing(uint256 listingId) external view returns (Listing memory);
    function getHighestBid(uint256 listingId) external view returns (Bid memory);
}
