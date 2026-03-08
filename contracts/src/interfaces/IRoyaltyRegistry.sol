// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/**
 * @title IRoyaltyRegistry
 * @dev Interface for the royalty registry supporting EIP-2981
 */
interface IRoyaltyRegistry {
    /// @notice Royalty info structure
    struct RoyaltyInfo {
        address receiver;
        uint96 royaltyBps;  // Basis points (100 = 1%)
    }

    /// @notice Emitted when royalty is set for a token
    event RoyaltySet(
        address indexed collection,
        uint256 indexed tokenId,
        address receiver,
        uint96 royaltyBps
    );

    /// @notice Emitted when default royalty is set for a collection
    event DefaultRoyaltySet(
        address indexed collection,
        address receiver,
        uint96 royaltyBps
    );

    /// @notice Get royalty info for a specific token sale
    function getRoyaltyInfo(
        address collection,
        uint256 tokenId,
        uint256 salePrice
    ) external view returns (address receiver, uint256 royaltyAmount);

    /// @notice Set royalty for a specific token
    function setTokenRoyalty(
        address collection,
        uint256 tokenId,
        address receiver,
        uint96 royaltyBps
    ) external;

    /// @notice Set default royalty for entire collection
    function setDefaultRoyalty(
        address collection,
        address receiver,
        uint96 royaltyBps
    ) external;
}
