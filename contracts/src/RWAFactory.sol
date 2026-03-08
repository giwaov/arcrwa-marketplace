// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./tokens/RWAToken.sol";

/**
 * @title RWAFactory
 * @author @0xGiwax
 * @dev Factory for deploying RWA token collections and minting assets
 * @notice Central hub for creating tokenized real-world assets on Arc Network
 */
contract RWAFactory is Ownable {
    // ============ State Variables ============
    
    /// @dev All deployed collections
    address[] public collections;
    
    /// @dev Collection address => exists
    mapping(address => bool) public isCollection;
    
    /// @dev Asset type => collection address (for categorized minting)
    mapping(string => address) public assetTypeToCollection;
    
    /// @dev User => their created collections
    mapping(address => address[]) public userCollections;
    
    /// @dev Default marketplace for all collections
    address public defaultMarketplace;
    
    /// @dev Default royalty registry
    address public royaltyRegistry;
    
    /// @dev Minting fee in USDC (6 decimals) - covers gas costs on Arc
    uint256 public mintingFee;

    // ============ Errors ============
    
    error CollectionDoesNotExist();
    error NotCollectionOwner();
    error EmptyName();
    error EmptySymbol();
    error InsufficientFee();
    error ZeroAddress();

    // ============ Events ============
    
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
    
    event MintingFeeUpdated(uint256 oldFee, uint256 newFee);
    event DefaultMarketplaceUpdated(address marketplace);
    event RoyaltyRegistryUpdated(address registry);

    // ============ Constructor ============
    
    constructor() Ownable(msg.sender) {
        mintingFee = 0; // Free minting on testnet
    }

    // ============ Collection Management ============
    
    /**
     * @dev Creates a new RWA token collection
     * @param name Collection name
     * @param symbol Collection symbol
     * @return collection Address of the new collection
     */
    function createCollection(
        string memory name,
        string memory symbol
    ) external returns (address collection) {
        if (bytes(name).length == 0) revert EmptyName();
        if (bytes(symbol).length == 0) revert EmptySymbol();

        RWAToken newCollection = new RWAToken(name, symbol, address(this));
        collection = address(newCollection);
        
        // Transfer ownership to creator
        newCollection.transferOwnership(msg.sender);
        
        // Set marketplace if configured
        if (defaultMarketplace != address(0)) {
            newCollection.setMarketplace(defaultMarketplace);
        }
        
        // Track collection
        collections.push(collection);
        isCollection[collection] = true;
        userCollections[msg.sender].push(collection);
        
        emit CollectionCreated(collection, msg.sender, name, symbol);
    }

    /**
     * @dev Creates a collection for a specific asset type
     * @param name Collection name
     * @param symbol Collection symbol
     * @param assetType Asset type identifier
     */
    function createTypedCollection(
        string memory name,
        string memory symbol,
        string memory assetType
    ) external returns (address collection) {
        collection = this.createCollection(name, symbol);
        assetTypeToCollection[assetType] = collection;
    }

    // ============ Minting Functions ============
    
    /**
     * @dev Mints a new RWA token in an existing collection
     * @param collection Collection address
     * @param tokenURI Metadata URI
     * @param name Asset name
     * @param description Asset description
     * @param assetType Type of asset
     * @param documentURI Legal documents URI
     * @param valuationUSD Valuation in USD (6 decimals)
     */
    function mintAsset(
        address collection,
        string memory tokenURI,
        string memory name,
        string memory description,
        string memory assetType,
        string memory documentURI,
        uint256 valuationUSD
    ) external payable returns (uint256 tokenId) {
        if (!isCollection[collection]) revert CollectionDoesNotExist();
        
        // Note: On Arc, msg.value is in USDC (native gas token)
        // For testnet, minting is free
        if (msg.value < mintingFee) revert InsufficientFee();

        tokenId = RWAToken(collection).mint(
            msg.sender,
            tokenURI,
            name,
            description,
            assetType,
            documentURI,
            valuationUSD
        );

        emit AssetMinted(collection, tokenId, msg.sender, assetType);
    }

    /**
     * @dev Batch mint multiple assets
     * @param collection Collection address
     * @param tokenURIs Array of metadata URIs
     * @param names Array of asset names
     * @param descriptions Array of descriptions
     * @param assetTypes Array of asset types
     * @param documentURIs Array of document URIs
     * @param valuationsUSD Array of valuations
     */
    function batchMintAssets(
        address collection,
        string[] memory tokenURIs,
        string[] memory names,
        string[] memory descriptions,
        string[] memory assetTypes,
        string[] memory documentURIs,
        uint256[] memory valuationsUSD
    ) external payable returns (uint256[] memory tokenIds) {
        if (!isCollection[collection]) revert CollectionDoesNotExist();
        
        uint256 count = tokenURIs.length;
        uint256 totalFee = mintingFee * count;
        if (msg.value < totalFee) revert InsufficientFee();

        tokenIds = new uint256[](count);
        
        for (uint256 i = 0; i < count; i++) {
            tokenIds[i] = RWAToken(collection).mint(
                msg.sender,
                tokenURIs[i],
                names[i],
                descriptions[i],
                assetTypes[i],
                documentURIs[i],
                valuationsUSD[i]
            );
            
            emit AssetMinted(collection, tokenIds[i], msg.sender, assetTypes[i]);
        }
    }

    // ============ View Functions ============
    
    /**
     * @dev Returns all collections
     */
    function getAllCollections() external view returns (address[] memory) {
        return collections;
    }

    /**
     * @dev Returns collections created by a user
     */
    function getUserCollections(address user) external view returns (address[] memory) {
        return userCollections[user];
    }

    /**
     * @dev Returns total number of collections
     */
    function totalCollections() external view returns (uint256) {
        return collections.length;
    }

    // ============ Admin Functions ============
    
    /**
     * @dev Updates the minting fee
     * @param newFee New fee in USDC (6 decimals)
     */
    function setMintingFee(uint256 newFee) external onlyOwner {
        uint256 oldFee = mintingFee;
        mintingFee = newFee;
        emit MintingFeeUpdated(oldFee, newFee);
    }

    /**
     * @dev Sets the default marketplace
     * @param marketplace Marketplace address
     */
    function setDefaultMarketplace(address marketplace) external onlyOwner {
        if (marketplace == address(0)) revert ZeroAddress();
        defaultMarketplace = marketplace;
        emit DefaultMarketplaceUpdated(marketplace);
    }

    /**
     * @dev Sets the royalty registry
     * @param registry Registry address
     */
    function setRoyaltyRegistry(address registry) external onlyOwner {
        if (registry == address(0)) revert ZeroAddress();
        royaltyRegistry = registry;
        emit RoyaltyRegistryUpdated(registry);
    }

    /**
     * @dev Withdraws collected fees (USDC on Arc)
     */
    function withdrawFees() external onlyOwner {
        uint256 balance = address(this).balance;
        (bool success, ) = payable(owner()).call{value: balance}("");
        require(success, "Transfer failed");
    }

    /// @dev Accept USDC (native gas on Arc)
    receive() external payable {}
}
