---
name: blockchain-dev
description: Blockchain development assistant. Use when developing smart contracts, DApps, or any blockchain-related code. Covers Solana, Ethereum/EVM, and Bitcoin ecosystems.
---

# Blockchain Development

## Development Flow

```
1. Analyze → Which chain? On-chain vs off-chain split?
2. Design → State, interfaces, access control, events
3. Implement → Read chain-specific reference
4. Security → Run security checklist before deploy
5. Test → Unit + integration + fork tests
6. Deploy → Local → Devnet → Mainnet
```

## When to Read References

### By Chain (pick one)
| Chain | Read |
|-------|------|
| Solana/Anchor | `reference/chains/solana.md` |
| Ethereum/EVM | `reference/chains/ethereum.md` |
| Bitcoin/Ordinals | `reference/chains/bitcoin.md` |

### Infrastructure
| Topic | Read |
|-------|------|
| Wallet, keys, signing | `reference/infrastructure/wallet.md` |
| Node deployment | `reference/infrastructure/node.md` |

### Core Concepts (for deep understanding)
| Topic | Read |
|-------|------|
| Consensus (PoW/PoS/BFT) | `reference/concepts/consensus.md` |
| P2P networking | `reference/concepts/p2p.md` |
| Data structures | `reference/concepts/data-structures.md` |
| Storage & state | `reference/concepts/storage.md` |
| Security patterns | `reference/concepts/security.md` |

## Chain Selection

| Need | Recommended |
|------|-------------|
| High TPS, low latency | Solana |
| EVM compatibility | Ethereum/L2 |
| Maximum decentralization | Bitcoin |
| Complex DeFi composability | Ethereum |
| NFT with low fees | Solana |
| Ordinals/Inscriptions | Bitcoin |

## Token Standards

| Chain | Fungible | NFT |
|-------|----------|-----|
| Solana | SPL Token | Metaplex |
| Ethereum | ERC-20 | ERC-721/1155 |
| Bitcoin | BRC-20/Runes | Ordinals |

## Security Checklist (before any deploy)

- [ ] Reentrancy check
- [ ] Overflow/underflow
- [ ] Access control
- [ ] Input validation
- [ ] Economic attack vectors

Read `reference/concepts/security.md` for full checklist.

## When to Ask User

- [ ] Handling real funds (mainnet)
- [ ] Upgrade mechanism design
- [ ] Token economics decisions
- [ ] Cross-chain bridge logic
- [ ] Oracle integration choice

## Output Format

```markdown
## Implementation

### Chain
[Solana/Ethereum/Bitcoin]

### Contracts
| File | Purpose |
|------|---------|
| `programs/xxx/src/lib.rs` | Main program |

### Security Considerations
- [Checked items]

### Deployment
- Network: [devnet/testnet/mainnet]
- Address: `xxx`

### Usage Example
[Code snippet]
```
