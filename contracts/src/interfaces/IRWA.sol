// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title IRWA
 * @dev Interface for Real World Asset tokens
 */
interface IRWA {
    /// @notice Asset metadata structure
    struct AssetMetadata {
        string name;
        string description;
        string assetType;      // e.g., "real_estate", "art", "commodity", "invoice"
        string documentURI;    // Legal documents, appraisals
        uint256 valuationUSD;  // Valuation in USD (6 decimals like USDC)
        uint256 createdAt;
        address originalOwner;
        bool isVerified;
    }

    /// @notice Emitted when asset metadata is updated
    event MetadataUpdated(uint256 indexed tokenId, string documentURI);
    
    /// @notice Emitted when asset is verified by authorized verifier
    event AssetVerified(uint256 indexed tokenId, address indexed verifier);

    /// @notice Get asset metadata
    function getAssetMetadata(uint256 tokenId) external view returns (AssetMetadata memory);
    
    /// @notice Check if token exists
    function exists(uint256 tokenId) external view returns (bool);
}
