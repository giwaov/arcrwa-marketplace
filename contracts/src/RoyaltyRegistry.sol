// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/interfaces/IERC2981.sol";
import "./interfaces/IRoyaltyRegistry.sol";

/**
 * @title RoyaltyRegistry
 * @author @0xGiwax
 * @dev Registry for managing creator royalties on RWA token sales
 * @notice Supports both per-token and collection-wide royalty settings
 */
contract RoyaltyRegistry is IRoyaltyRegistry, Ownable {
    // ============ Constants ============
    
    /// @dev Maximum royalty percentage (10% = 1000 bps)
    uint96 public constant MAX_ROYALTY_BPS = 1000;
    
    /// @dev Basis points denominator
    uint256 private constant BPS_DENOMINATOR = 10000;

    // ============ State Variables ============
    
    /// @dev Collection => Token ID => Royalty Info
    mapping(address => mapping(uint256 => RoyaltyInfo)) private _tokenRoyalties;
    
    /// @dev Collection => Default Royalty Info
    mapping(address => RoyaltyInfo) private _defaultRoyalties;
    
    /// @dev Collection => Authorized royalty setter
    mapping(address => address) public collectionAdmins;

    // ============ Errors ============
    
    error NotAuthorized();
    error RoyaltyTooHigh();
    error ZeroAddress();

    // ============ Events ============
    
    event CollectionAdminSet(address indexed collection, address indexed admin);

    // ============ Constructor ============
    
    constructor() Ownable(msg.sender) {}

    // ============ External Functions ============
    
    /**
     * @dev Gets royalty info for a specific token sale
     * @param collection NFT collection address
     * @param tokenId Token ID
     * @param salePrice Sale price to calculate royalty from
     * @return receiver Royalty recipient
     * @return royaltyAmount Royalty amount to pay
     */
    function getRoyaltyInfo(
        address collection,
        uint256 tokenId,
        uint256 salePrice
    ) external view override returns (address receiver, uint256 royaltyAmount) {
        // First try ERC2981 on the collection itself
        if (_supportsERC2981(collection)) {
            try IERC2981(collection).royaltyInfo(tokenId, salePrice) returns (
                address erc2981Receiver,
                uint256 erc2981Amount
            ) {
                if (erc2981Receiver != address(0)) {
                    return (erc2981Receiver, erc2981Amount);
                }
            } catch {}
        }
        
        // Then check token-specific royalty in registry
        RoyaltyInfo memory tokenRoyalty = _tokenRoyalties[collection][tokenId];
        if (tokenRoyalty.receiver != address(0)) {
            royaltyAmount = (salePrice * tokenRoyalty.royaltyBps) / BPS_DENOMINATOR;
            return (tokenRoyalty.receiver, royaltyAmount);
        }
        
        // Finally fall back to collection default
        RoyaltyInfo memory defaultRoyalty = _defaultRoyalties[collection];
        if (defaultRoyalty.receiver != address(0)) {
            royaltyAmount = (salePrice * defaultRoyalty.royaltyBps) / BPS_DENOMINATOR;
            return (defaultRoyalty.receiver, royaltyAmount);
        }
        
        // No royalty configured
        return (address(0), 0);
    }

    /**
     * @dev Sets royalty for a specific token
     * @param collection NFT collection address
     * @param tokenId Token ID
     * @param receiver Royalty recipient
     * @param royaltyBps Royalty in basis points
     */
    function setTokenRoyalty(
        address collection,
        uint256 tokenId,
        address receiver,
        uint96 royaltyBps
    ) external override {
        _checkAuthorized(collection);
        if (royaltyBps > MAX_ROYALTY_BPS) revert RoyaltyTooHigh();
        if (receiver == address(0) && royaltyBps > 0) revert ZeroAddress();
        
        _tokenRoyalties[collection][tokenId] = RoyaltyInfo({
            receiver: receiver,
            royaltyBps: royaltyBps
        });
        
        emit RoyaltySet(collection, tokenId, receiver, royaltyBps);
    }

    /**
     * @dev Sets default royalty for an entire collection
     * @param collection NFT collection address
     * @param receiver Royalty recipient
     * @param royaltyBps Royalty in basis points
     */
    function setDefaultRoyalty(
        address collection,
        address receiver,
        uint96 royaltyBps
    ) external override {
        _checkAuthorized(collection);
        if (royaltyBps > MAX_ROYALTY_BPS) revert RoyaltyTooHigh();
        if (receiver == address(0) && royaltyBps > 0) revert ZeroAddress();
        
        _defaultRoyalties[collection] = RoyaltyInfo({
            receiver: receiver,
            royaltyBps: royaltyBps
        });
        
        emit DefaultRoyaltySet(collection, receiver, royaltyBps);
    }

    /**
     * @dev Batch set royalties for multiple tokens
     * @param collection NFT collection address
     * @param tokenIds Array of token IDs
     * @param receivers Array of royalty recipients
     * @param royaltiesBps Array of royalties in basis points
     */
    function batchSetTokenRoyalties(
        address collection,
        uint256[] calldata tokenIds,
        address[] calldata receivers,
        uint96[] calldata royaltiesBps
    ) external {
        _checkAuthorized(collection);
        
        uint256 length = tokenIds.length;
        require(
            receivers.length == length && royaltiesBps.length == length,
            "Length mismatch"
        );
        
        for (uint256 i = 0; i < length; i++) {
            if (royaltiesBps[i] > MAX_ROYALTY_BPS) revert RoyaltyTooHigh();
            if (receivers[i] == address(0) && royaltiesBps[i] > 0) revert ZeroAddress();
            
            _tokenRoyalties[collection][tokenIds[i]] = RoyaltyInfo({
                receiver: receivers[i],
                royaltyBps: royaltiesBps[i]
            });
            
            emit RoyaltySet(collection, tokenIds[i], receivers[i], royaltiesBps[i]);
        }
    }

    // ============ View Functions ============
    
    /**
     * @dev Gets token-specific royalty info (without calculation)
     */
    function getTokenRoyalty(
        address collection,
        uint256 tokenId
    ) external view returns (RoyaltyInfo memory) {
        return _tokenRoyalties[collection][tokenId];
    }

    /**
     * @dev Gets collection default royalty info
     */
    function getDefaultRoyalty(
        address collection
    ) external view returns (RoyaltyInfo memory) {
        return _defaultRoyalties[collection];
    }

    // ============ Admin Functions ============
    
    /**
     * @dev Sets the admin for a collection
     * @param collection NFT collection address
     * @param admin Admin address
     */
    function setCollectionAdmin(
        address collection,
        address admin
    ) external onlyOwner {
        collectionAdmins[collection] = admin;
        emit CollectionAdminSet(collection, admin);
    }

    // ============ Internal Functions ============
    
    function _checkAuthorized(address collection) internal view {
        if (
            msg.sender != owner() &&
            msg.sender != collectionAdmins[collection] &&
            msg.sender != Ownable(collection).owner()
        ) {
            revert NotAuthorized();
        }
    }

    function _supportsERC2981(address collection) internal view returns (bool) {
        try IERC165(collection).supportsInterface(type(IERC2981).interfaceId) returns (bool supported) {
            return supported;
        } catch {
            return false;
        }
    }
}
