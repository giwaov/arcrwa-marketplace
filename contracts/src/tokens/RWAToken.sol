// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../interfaces/IRWA.sol";

/**
 * @title RWAToken
 * @author @0xGiwax
 * @dev ERC721 token representing Real World Assets on Arc Network
 * @notice Each token represents ownership/fractional rights to a real-world asset
 */
contract RWAToken is ERC721, ERC721URIStorage, ERC721Enumerable, Ownable, ReentrancyGuard, IRWA {
    // ============ State Variables ============
    
    uint256 private _nextTokenId;
    address public factory;
    address public marketplace;
    
    /// @dev Token ID => Asset Metadata
    mapping(uint256 => AssetMetadata) private _assetMetadata;
    
    /// @dev Authorized verifiers who can verify assets
    mapping(address => bool) public verifiers;

    // ============ Errors ============
    
    error NotFactory();
    error NotOwnerOrApproved();
    error NotVerifier();
    error TokenDoesNotExist();
    error EmptyName();
    error InvalidValuation();
    error AlreadyVerified();

    // ============ Events ============
    
    event AssetMinted(
        uint256 indexed tokenId,
        address indexed owner,
        string assetType,
        uint256 valuationUSD
    );
    
    event VerifierUpdated(address indexed verifier, bool status);
    event MarketplaceUpdated(address indexed marketplace);

    // ============ Modifiers ============
    
    modifier onlyFactory() {
        if (msg.sender != factory) revert NotFactory();
        _;
    }

    modifier onlyVerifier() {
        if (!verifiers[msg.sender]) revert NotVerifier();
        _;
    }

    // ============ Constructor ============
    
    constructor(
        string memory name_,
        string memory symbol_,
        address factory_
    ) ERC721(name_, symbol_) Ownable(msg.sender) {
        factory = factory_;
    }

    // ============ Minting Functions ============
    
    /**
     * @dev Mints a new RWA token - only callable by factory
     * @param to Recipient address
     * @param tokenURI_ Metadata URI
     * @param name_ Asset name
     * @param description_ Asset description
     * @param assetType_ Type of asset (real_estate, art, etc.)
     * @param documentURI_ URI to legal documents
     * @param valuationUSD_ Valuation in USD (6 decimals)
     */
    function mint(
        address to,
        string memory tokenURI_,
        string memory name_,
        string memory description_,
        string memory assetType_,
        string memory documentURI_,
        uint256 valuationUSD_
    ) external onlyFactory nonReentrant returns (uint256) {
        if (bytes(name_).length == 0) revert EmptyName();
        if (valuationUSD_ == 0) revert InvalidValuation();

        uint256 tokenId = _nextTokenId++;
        
        _assetMetadata[tokenId] = AssetMetadata({
            name: name_,
            description: description_,
            assetType: assetType_,
            documentURI: documentURI_,
            valuationUSD: valuationUSD_,
            createdAt: block.timestamp,
            originalOwner: to,
            isVerified: false
        });

        _safeMint(to, tokenId);
        _setTokenURI(tokenId, tokenURI_);

        emit AssetMinted(tokenId, to, assetType_, valuationUSD_);
        
        return tokenId;
    }

    // ============ Verification Functions ============
    
    /**
     * @dev Verifies an asset - only callable by authorized verifiers
     * @param tokenId Token to verify
     */
    function verifyAsset(uint256 tokenId) external onlyVerifier {
        if (!_exists(tokenId)) revert TokenDoesNotExist();
        if (_assetMetadata[tokenId].isVerified) revert AlreadyVerified();
        
        _assetMetadata[tokenId].isVerified = true;
        
        emit AssetVerified(tokenId, msg.sender);
    }

    /**
     * @dev Updates verifier status
     * @param verifier Address to update
     * @param status New status
     */
    function setVerifier(address verifier, bool status) external onlyOwner {
        verifiers[verifier] = status;
        emit VerifierUpdated(verifier, status);
    }

    // ============ Metadata Functions ============
    
    /**
     * @dev Updates document URI for an asset
     * @param tokenId Token to update
     * @param documentURI_ New document URI
     */
    function updateDocumentURI(uint256 tokenId, string memory documentURI_) external {
        if (!_exists(tokenId)) revert TokenDoesNotExist();
        if (ownerOf(tokenId) != msg.sender && !isApprovedForAll(ownerOf(tokenId), msg.sender)) {
            revert NotOwnerOrApproved();
        }
        
        _assetMetadata[tokenId].documentURI = documentURI_;
        
        emit MetadataUpdated(tokenId, documentURI_);
    }

    /**
     * @dev Returns asset metadata
     * @param tokenId Token to query
     */
    function getAssetMetadata(uint256 tokenId) external view override returns (AssetMetadata memory) {
        if (!_exists(tokenId)) revert TokenDoesNotExist();
        return _assetMetadata[tokenId];
    }

    /**
     * @dev Check if token exists
     * @param tokenId Token to check
     */
    function exists(uint256 tokenId) external view override returns (bool) {
        return _exists(tokenId);
    }

    // ============ Admin Functions ============
    
    /**
     * @dev Sets the marketplace address for approvals
     * @param marketplace_ New marketplace address
     */
    function setMarketplace(address marketplace_) external onlyOwner {
        marketplace = marketplace_;
        emit MarketplaceUpdated(marketplace_);
    }

    // ============ Internal Functions ============
    
    function _exists(uint256 tokenId) internal view returns (bool) {
        return tokenId < _nextTokenId && _ownerOf(tokenId) != address(0);
    }

    // ============ Required Overrides ============
    
    function _update(address to, uint256 tokenId, address auth)
        internal
        override(ERC721, ERC721Enumerable)
        returns (address)
    {
        return super._update(to, tokenId, auth);
    }

    function _increaseBalance(address account, uint128 value)
        internal
        override(ERC721, ERC721Enumerable)
    {
        super._increaseBalance(account, value);
    }

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721, ERC721URIStorage)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721URIStorage, ERC721Enumerable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
