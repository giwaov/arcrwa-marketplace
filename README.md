# ArcRWA Marketplace 🏠

A decentralized marketplace for tokenized Real World Assets (RWAs) built on [Arc Network](https://arc.network).

**Author**: [@0xGiwax](https://x.com/0xGiwax)

## 🌐 Overview

ArcRWA Marketplace enables:
- **Tokenization**: Mint ERC721 tokens representing real-world assets (real estate, art, commodities, invoices)
- **Trading**: Fixed-price sales and English auctions with USDC payments
- **Royalties**: Creator royalties on secondary sales (EIP-2981 compatible)
- **Verification**: Optional asset verification by authorized verifiers

## ✨ Why Arc Network?

- **USDC as Gas**: Stable, predictable transaction costs
- **Sub-second Finality**: Near-instant settlement
- **Institutional Focus**: Compliance-friendly design (Circle, Visa, BlackRock partnerships)
- **EVM Compatible**: Standard Solidity tooling works out-of-the-box

## 🏗️ Architecture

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

## 📁 Project Structure

```
arcrwa-marketplace/
├── contracts/              # Solidity smart contracts (Foundry)
│   ├── src/
│   │   ├── RWAFactory.sol
│   │   ├── Marketplace.sol
│   │   ├── RoyaltyRegistry.sol
│   │   ├── HelloArc.sol
│   │   ├── interfaces/
│   │   └── tokens/
│   │       └── RWAToken.sol
│   ├── test/
│   ├── script/
│   └── README.md
│
└── frontend/               # (Coming soon)
```

## 🚀 Quick Start

### Prerequisites

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### Get Testnet USDC

- Visit [Circle Faucet](https://faucet.circle.com/)
- Select "Arc Testnet"
- Enter your wallet address

### Build & Test

```bash
cd contracts

# Install dependencies
forge install OpenZeppelin/openzeppelin-contracts --no-commit

# Build
forge build

# Test
forge test
```

### Deploy

```bash
cp .env.example .env
# Add your PRIVATE_KEY to .env

source .env

forge script script/DeployArcRWA.s.sol:DeployArcRWA \
  --rpc-url $ARC_TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast
```

## 📋 Contracts

| Contract | Description |
|----------|-------------|
| `RWAFactory` | Factory for creating collections and minting RWA tokens |
| `RWAToken` | ERC721 token with asset metadata and verification |
| `Marketplace` | Trading engine (fixed price + auctions) |
| `RoyaltyRegistry` | Creator royalty management |
| `HelloArc` | Simple demo contract |

## 🌐 Network Configuration

| Property | Value |
|----------|-------|
| Network | Arc Testnet |
| RPC URL | `https://rpc.testnet.arc.network` |
| Chain ID | `5042002` |
| Currency | USDC |
| Explorer | [testnet.arcscan.app](https://testnet.arcscan.app) |
| Faucet | [faucet.circle.com](https://faucet.circle.com) |

## 🗺️ Roadmap

- [x] **Phase 1**: Core smart contracts (Factory, Token, Marketplace, Royalties)
- [ ] **Phase 2**: Frontend integration (Next.js + Tailwind)
- [ ] **Phase 3**: TheGraph subgraph for indexing
- [ ] **Phase 4**: Mainnet deployment & audit

## 🔗 Resources

- [Arc Documentation](https://docs.arc.network)
- [Arc Explorer](https://testnet.arcscan.app)
- [Circle Faucet](https://faucet.circle.com)
- [Discord](https://discord.com/invite/buildonarc)
- [Foundry Book](https://book.getfoundry.sh/)

## 📄 License

MIT

---

Built with 💜 by [@0xGiwax](https://x.com/0xGiwax)
