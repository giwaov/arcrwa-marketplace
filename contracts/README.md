# ArcRWA Marketplace

A decentralized marketplace for tokenized Real World Assets (RWAs) built on [Arc Network](https://arc.network) Testnet.

**Author**: @0xGiwax

## Overview

ArcRWA Marketplace enables:
- **Tokenization**: Mint ERC721 tokens representing real-world assets (real estate, art, commodities, invoices)
- **Trading**: Fixed-price sales and English auctions with USDC payments
- **Royalties**: Creator royalties on secondary sales (EIP-2981 compatible)
- **Verification**: Optional asset verification by authorized verifiers

## Why Arc Network?

- **USDC as Gas**: Stable, predictable transaction costs
- **Sub-second Finality**: Near-instant settlement
- **Institutional Focus**: Compliance-friendly design (Circle, Visa, BlackRock partnerships)
- **EVM Compatible**: Standard Solidity tooling works out-of-the-box

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      ArcRWA Marketplace                      │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌─────────────┐   ┌─────────────┐   ┌──────────────────┐   │
│  │ RWAFactory  │──▶│  RWAToken   │◀──│   Marketplace    │   │
│  │             │   │  (ERC721)   │   │                  │   │
│  │ - Create    │   │             │   │ - Fixed Price    │   │
│  │   collections│  │ - Metadata  │   │ - Auctions       │   │
│  │ - Mint      │   │ - Verify    │   │ - Settlements    │   │
│  │   assets    │   │             │   │                  │   │
│  └─────────────┘   └─────────────┘   └────────┬─────────┘   │
│                                               │              │
│                    ┌──────────────────────────▼──────────┐  │
│                    │         RoyaltyRegistry             │  │
│                    │                                     │  │
│                    │  - Per-token royalties              │  │
│                    │  - Collection defaults              │  │
│                    │  - EIP-2981 support                 │  │
│                    └─────────────────────────────────────┘  │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

## Quick Start

### Prerequisites

1. **Install Foundry**
   ```bash
   curl -L https://foundry.paradigm.xyz | bash
   foundryup
   ```

2. **Get Testnet USDC**
   - Visit [Circle Faucet](https://faucet.circle.com/)
   - Select "Arc Testnet"
   - Enter your wallet address

### Setup

```bash
cd arc-project

# Install OpenZeppelin dependencies
forge install OpenZeppelin/openzeppelin-contracts --no-commit

# Copy environment file
cp .env.example .env
# Edit .env with your private key
```

### Build & Test

```bash
# Build contracts
forge build

# Run tests
forge test

# Run tests with gas reporting
forge test --gas-report

# Run specific test with verbosity
forge test --match-test test_BuyNow -vvvv
```

### Deploy

```bash
source .env

# Deploy all contracts
forge script script/DeployArcRWA.s.sol:DeployArcRWA \
  --rpc-url $ARC_TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast

# Create a collection
COLLECTION_NAME="My RWA Collection" \
COLLECTION_SYMBOL="MRWA" \
forge script script/DeployArcRWA.s.sol:CreateCollection \
  --rpc-url $ARC_TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast
```

## Contracts

| Contract | Description |
|----------|-------------|
| `RWAFactory` | Factory for creating collections and minting RWA tokens |
| `RWAToken` | ERC721 token with asset metadata and verification |
| `Marketplace` | Trading engine (fixed price + auctions) |
| `RoyaltyRegistry` | Creator royalty management |

## Network Configuration

| Property | Value |
|----------|-------|
| Network | Arc Testnet |
| RPC URL | `https://rpc.testnet.arc.network` |
| Chain ID | `5042002` |
| Currency | USDC |
| Explorer | [testnet.arcscan.app](https://testnet.arcscan.app) |
| Faucet | [faucet.circle.com](https://faucet.circle.com) |

## Interacting with Contracts

```bash
# Read collection count
cast call $RWA_FACTORY "totalCollections()(uint256)" --rpc-url $ARC_TESTNET_RPC_URL

# Get asset metadata
cast call $COLLECTION "getAssetMetadata(uint256)" 0 --rpc-url $ARC_TESTNET_RPC_URL

# Create a listing (requires approval first)
cast send $MARKETPLACE "createListing(address,uint256,uint256,uint256,uint8,uint256)" \
  $COLLECTION 0 100000000000000000000 0 0 0 \
  --rpc-url $ARC_TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY

# Buy a listing
cast send $MARKETPLACE "buyNow(uint256)" 1 \
  --value 100000000000000000000 \
  --rpc-url $ARC_TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY
```

## Project Structure

```
contracts/
├── src/
│   ├── interfaces/
│   │   ├── IRWA.sol
│   │   ├── IMarketplace.sol
│   │   └── IRoyaltyRegistry.sol
│   ├── tokens/
│   │   └── RWAToken.sol
│   ├── HelloArc.sol
│   ├── RWAFactory.sol
│   ├── Marketplace.sol
│   └── RoyaltyRegistry.sol
├── test/
│   ├── HelloArc.t.sol
│   ├── Integration.t.sol
│   ├── RWAFactory.t.sol
│   ├── Marketplace.t.sol
│   └── RoyaltyRegistry.t.sol
├── script/
│   ├── DeployArcRWA.s.sol
│   └── DeployHelloArc.s.sol
├── foundry.toml
├── .env.example
└── README.md
```

## Roadmap

- [x] **Phase 1**: Core smart contracts (Factory, Token, Marketplace, Royalties)
- [ ] **Phase 2**: Frontend integration (Next.js + Tailwind)
- [ ] **Phase 3**: TheGraph subgraph for indexing
- [ ] **Phase 4**: Open-source release & bug bounties

## Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Submit a PR

## Resources

- [Arc Documentation](https://docs.arc.network)
- [Arc Explorer](https://testnet.arcscan.app)
- [Circle Faucet](https://faucet.circle.com)
- [Discord](https://discord.com/invite/buildonarc)
- [Foundry Book](https://book.getfoundry.sh/)

## License

MIT
