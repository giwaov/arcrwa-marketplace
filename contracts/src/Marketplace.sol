// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "./interfaces/IMarketplace.sol";
import "./interfaces/IRoyaltyRegistry.sol";

/**
 * @title Marketplace
 * @author @0xGiwax
 * @dev Decentralized marketplace for trading RWA tokens on Arc Network
 * @notice Supports fixed-price sales and English auctions with USDC payments
 */
contract Marketplace is IMarketplace, Ownable, ReentrancyGuard {
    // ============ State Variables ============
    
    uint256 private _nextListingId;
    
    /// @dev Listing ID => Listing
    mapping(uint256 => Listing) public listings;
    
    /// @dev Listing ID => Highest Bid
    mapping(uint256 => Bid) public highestBids;
    
    /// @dev Listing ID => Bidder => Pending withdrawal amount
    mapping(uint256 => mapping(address => uint256)) public pendingWithdrawals;
    
    /// @dev NFT Contract => Token ID => Active Listing ID (0 if none)
    mapping(address => mapping(uint256 => uint256)) public activeListings;
    
    /// @dev Royalty registry for creator royalties
    IRoyaltyRegistry public royaltyRegistry;
    
    /// @dev Platform fee in basis points (100 = 1%)
    uint256 public platformFeeBps;
    
    /// @dev Platform fee recipient
    address public feeRecipient;
    
    /// @dev Minimum auction duration
    uint256 public constant MIN_AUCTION_DURATION = 1 hours;
    
    /// @dev Maximum auction duration
    uint256 public constant MAX_AUCTION_DURATION = 30 days;
    
    /// @dev Auction extension time when bid placed near end
    uint256 public constant AUCTION_EXTENSION = 10 minutes;

    // ============ Errors ============
    
    error NotTokenOwner();
    error NotListingSeller();
    error ListingNotActive();
    error ListingNotAuction();
    error ListingNotFixedPrice();
    error AuctionNotEnded();
    error AuctionEnded();
    error InvalidPrice();
    error InvalidDuration();
    error InsufficientPayment();
    error BidTooLow();
    error NoBidsPlaced();
    error TransferFailed();
    error TokenAlreadyListed();
    error ZeroAddress();
    error NothingToWithdraw();
    error SelfBidding();

    // ============ Constructor ============
    
    constructor(address feeRecipient_, uint256 platformFeeBps_) Ownable(msg.sender) {
        if (feeRecipient_ == address(0)) revert ZeroAddress();
        feeRecipient = feeRecipient_;
        platformFeeBps = platformFeeBps_; // e.g., 250 = 2.5%
    }

    // ============ Listing Functions ============
    
    /**
     * @dev Creates a new listing
     * @param nftContract NFT contract address
     * @param tokenId Token ID to list
     * @param price Starting/fixed price in USDC (18 decimals on Arc native)
     * @param duration Auction duration (0 for fixed price = no expiry)
     * @param listingType Fixed price or auction
     * @param minBidIncrement Minimum bid increment for auctions
     */
    function createListing(
        address nftContract,
        uint256 tokenId,
        uint256 price,
        uint256 duration,
        ListingType listingType,
        uint256 minBidIncrement
    ) external override nonReentrant returns (uint256 listingId) {
        if (price == 0) revert InvalidPrice();
        
        IERC721 nft = IERC721(nftContract);
        if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
        
        // Check not already listed
        if (activeListings[nftContract][tokenId] != 0) revert TokenAlreadyListed();
        
        // Validate auction duration
        if (listingType == ListingType.Auction) {
            if (duration < MIN_AUCTION_DURATION || duration > MAX_AUCTION_DURATION) {
                revert InvalidDuration();
            }
        }
        
        // Transfer NFT to marketplace
        nft.transferFrom(msg.sender, address(this), tokenId);
        
        listingId = ++_nextListingId;
        
        uint256 endTime = listingType == ListingType.Auction 
            ? block.timestamp + duration 
            : 0; // No expiry for fixed price
        
        listings[listingId] = Listing({
            listingId: listingId,
            seller: msg.sender,
            nftContract: nftContract,
            tokenId: tokenId,
            price: price,
            minBidIncrement: minBidIncrement,
            startTime: block.timestamp,
            endTime: endTime,
            listingType: listingType,
            status: ListingStatus.Active
        });
        
        activeListings[nftContract][tokenId] = listingId;
        
        emit Listed(listingId, msg.sender, nftContract, tokenId, price, listingType);
    }

    /**
     * @dev Buy a fixed-price listing
     * @param listingId Listing to purchase
     */
    function buyNow(uint256 listingId) external payable override nonReentrant {
        Listing storage listing = listings[listingId];
        
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        if (listing.listingType != ListingType.FixedPrice) revert ListingNotFixedPrice();
        if (msg.value < listing.price) revert InsufficientPayment();
        
        _executeSale(listingId, msg.sender, listing.price);
    }

    /**
     * @dev Place a bid on an auction
     * @param listingId Listing to bid on
     * @param amount Bid amount (for compatibility, actual payment via msg.value)
     */
    function placeBid(uint256 listingId, uint256 amount) external payable override nonReentrant {
        Listing storage listing = listings[listingId];
        
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        if (listing.listingType != ListingType.Auction) revert ListingNotAuction();
        if (block.timestamp >= listing.endTime) revert AuctionEnded();
        if (msg.sender == listing.seller) revert SelfBidding();
        
        // Use msg.value as the bid amount on Arc (USDC native)
        uint256 bidAmount = msg.value;
        if (bidAmount < amount) revert InsufficientPayment();
        
        Bid storage currentHighest = highestBids[listingId];
        
        // First bid must meet reserve price
        if (currentHighest.bidder == address(0)) {
            if (bidAmount < listing.price) revert BidTooLow();
        } else {
            // Subsequent bids must exceed by minimum increment
            if (bidAmount < currentHighest.amount + listing.minBidIncrement) {
                revert BidTooLow();
            }
            
            // Add previous highest bidder's funds to pending withdrawals
            pendingWithdrawals[listingId][currentHighest.bidder] += currentHighest.amount;
        }
        
        // Update highest bid
        highestBids[listingId] = Bid({
            bidder: msg.sender,
            amount: bidAmount,
            timestamp: block.timestamp
        });
        
        // Extend auction if bid placed in final minutes
        if (listing.endTime - block.timestamp < AUCTION_EXTENSION) {
            listing.endTime = block.timestamp + AUCTION_EXTENSION;
        }
        
        emit BidPlaced(listingId, msg.sender, bidAmount);
    }

    /**
     * @dev Settle a completed auction
     * @param listingId Listing to settle
     */
    function settleAuction(uint256 listingId) external override nonReentrant {
        Listing storage listing = listings[listingId];
        
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        if (listing.listingType != ListingType.Auction) revert ListingNotAuction();
        if (block.timestamp < listing.endTime) revert AuctionNotEnded();
        
        Bid storage winningBid = highestBids[listingId];
        
        if (winningBid.bidder == address(0)) {
            // No bids - return NFT to seller
            listing.status = ListingStatus.Cancelled;
            activeListings[listing.nftContract][listing.tokenId] = 0;
            
            IERC721(listing.nftContract).transferFrom(
                address(this),
                listing.seller,
                listing.tokenId
            );
            
            emit ListingCancelled(listingId);
        } else {
            // Execute sale to highest bidder
            _executeSale(listingId, winningBid.bidder, winningBid.amount);
            
            emit AuctionSettled(listingId, winningBid.bidder, winningBid.amount);
        }
    }

    /**
     * @dev Cancel a listing (only if no bids for auctions)
     * @param listingId Listing to cancel
     */
    function cancelListing(uint256 listingId) external override nonReentrant {
        Listing storage listing = listings[listingId];
        
        if (listing.seller != msg.sender) revert NotListingSeller();
        if (listing.status != ListingStatus.Active) revert ListingNotActive();
        
        // Can't cancel auction with bids
        if (listing.listingType == ListingType.Auction) {
            if (highestBids[listingId].bidder != address(0)) {
                revert NoBidsPlaced(); // Actually means bids exist, can't cancel
            }
        }
        
        listing.status = ListingStatus.Cancelled;
        activeListings[listing.nftContract][listing.tokenId] = 0;
        
        // Return NFT to seller
        IERC721(listing.nftContract).transferFrom(
            address(this),
            listing.seller,
            listing.tokenId
        );
        
        emit ListingCancelled(listingId);
    }

    /**
     * @dev Withdraw outbid funds
     * @param listingId Listing to withdraw from
     */
    function withdrawBid(uint256 listingId) external nonReentrant {
        uint256 amount = pendingWithdrawals[listingId][msg.sender];
        if (amount == 0) revert NothingToWithdraw();
        
        pendingWithdrawals[listingId][msg.sender] = 0;
        
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        if (!success) revert TransferFailed();
    }

    // ============ Internal Functions ============
    
    function _executeSale(
        uint256 listingId,
        address buyer,
        uint256 salePrice
    ) internal {
        Listing storage listing = listings[listingId];
        
        listing.status = ListingStatus.Sold;
        activeListings[listing.nftContract][listing.tokenId] = 0;
        
        uint256 platformFee = (salePrice * platformFeeBps) / 10000;
        uint256 royaltyAmount = 0;
        address royaltyReceiver;
        
        // Calculate royalty if registry is set
        if (address(royaltyRegistry) != address(0)) {
            (royaltyReceiver, royaltyAmount) = royaltyRegistry.getRoyaltyInfo(
                listing.nftContract,
                listing.tokenId,
                salePrice
            );
        }
        
        uint256 sellerProceeds = salePrice - platformFee - royaltyAmount;
        
        // Transfer NFT to buyer
        IERC721(listing.nftContract).transferFrom(
            address(this),
            buyer,
            listing.tokenId
        );
        
        // Pay platform fee
        if (platformFee > 0) {
            (bool feeSuccess, ) = payable(feeRecipient).call{value: platformFee}("");
            if (!feeSuccess) revert TransferFailed();
        }
        
        // Pay royalty
        if (royaltyAmount > 0 && royaltyReceiver != address(0)) {
            (bool royaltySuccess, ) = payable(royaltyReceiver).call{value: royaltyAmount}("");
            if (!royaltySuccess) revert TransferFailed();
        }
        
        // Pay seller
        (bool sellerSuccess, ) = payable(listing.seller).call{value: sellerProceeds}("");
        if (!sellerSuccess) revert TransferFailed();
        
        emit Sale(listingId, buyer, listing.seller, salePrice, royaltyAmount);
    }

    // ============ View Functions ============
    
    function getListing(uint256 listingId) external view override returns (Listing memory) {
        return listings[listingId];
    }

    function getHighestBid(uint256 listingId) external view override returns (Bid memory) {
        return highestBids[listingId];
    }

    function getPendingWithdrawal(uint256 listingId, address bidder) external view returns (uint256) {
        return pendingWithdrawals[listingId][bidder];
    }

    function isListed(address nftContract, uint256 tokenId) external view returns (bool) {
        return activeListings[nftContract][tokenId] != 0;
    }

    // ============ Admin Functions ============
    
    function setRoyaltyRegistry(address registry) external onlyOwner {
        royaltyRegistry = IRoyaltyRegistry(registry);
    }

    function setPlatformFee(uint256 newFeeBps) external onlyOwner {
        require(newFeeBps <= 1000, "Fee too high"); // Max 10%
        platformFeeBps = newFeeBps;
    }

    function setFeeRecipient(address newRecipient) external onlyOwner {
        if (newRecipient == address(0)) revert ZeroAddress();
        feeRecipient = newRecipient;
    }

    /// @dev Accept USDC (native gas on Arc)
    receive() external payable {}
}
