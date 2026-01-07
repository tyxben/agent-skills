# Consensus Algorithms

Blockchain consensus mechanisms and their implementations.

## Overview

| Algorithm | Used By | Finality | TPS | Energy |
|-----------|---------|----------|-----|--------|
| PoW | Bitcoin, Ethereum Classic | Probabilistic | ~7 | High |
| PoS | Ethereum, Cardano | Probabilistic | ~15-30 | Low |
| DPoS | EOS, Tron | Fast | ~1000+ | Low |
| PoH + PoS | Solana | Fast | ~65000 | Low |
| Tendermint BFT | Cosmos | Instant | ~1000 | Low |
| Nakamoto + PoS | Bitcoin (proposed) | Probabilistic | ~7 | Medium |

---

## Proof of Work (PoW)

### Core Concept

```
Block Header → Hash(nonce + data) < Target Difficulty
```

Miners compete to find a valid nonce.

### Bitcoin PoW

```python
import hashlib

def mine_block(block_header: bytes, difficulty: int) -> int:
    target = 2 ** (256 - difficulty)
    nonce = 0

    while True:
        data = block_header + nonce.to_bytes(4, 'little')
        hash_result = hashlib.sha256(hashlib.sha256(data).digest()).digest()
        hash_int = int.from_bytes(hash_result, 'little')

        if hash_int < target:
            return nonce
        nonce += 1
```

### Difficulty Adjustment

```
Bitcoin: Every 2016 blocks (~2 weeks)
New Difficulty = Old Difficulty × (2 weeks / Actual Time)
```

### Security

- 51% attack requires majority hashpower
- Selfish mining strategies
- Block withholding attacks

---

## Proof of Stake (PoS)

### Core Concept

```
Validator Selection ∝ Staked Amount × Randomness
```

### Ethereum PoS (Casper FFG + LMD GHOST)

```
Slots (12s) → Epochs (32 slots)
    ↓
Proposer selected per slot
    ↓
Attesters vote on blocks
    ↓
Finality after 2 epochs (2/3 votes)
```

### Validator Duties

```python
class Validator:
    def __init__(self, stake: int, pubkey: bytes):
        self.stake = stake
        self.pubkey = pubkey
        self.effective_balance = min(stake, 32 * 10**18)

    def propose_block(self, slot: int) -> Block:
        # Selected based on RANDAO
        pass

    def attest(self, block: Block) -> Attestation:
        # Vote for block in current epoch
        return Attestation(
            slot=block.slot,
            beacon_block_root=block.root,
            source=self.justified_checkpoint,
            target=self.current_checkpoint,
        )
```

### Slashing Conditions

| Violation | Penalty |
|-----------|---------|
| Double voting | 1/32 of stake |
| Surround voting | 1/32 of stake |
| Proposer slashing | Up to full stake |
| Inactivity leak | Gradual drain |

---

## Delegated Proof of Stake (DPoS)

### Core Concept

```
Token Holders → Vote for Delegates → Delegates produce blocks
```

### Block Production (Round Robin)

```python
class DPoS:
    def __init__(self, delegates: List[Delegate], block_time: int):
        self.delegates = delegates  # e.g., 21 for EOS
        self.block_time = block_time

    def get_producer(self, slot: int) -> Delegate:
        # Round-robin among elected delegates
        index = slot % len(self.delegates)
        return self.delegates[index]

    def elect_delegates(self, votes: Dict[Delegate, int]) -> List[Delegate]:
        # Top N by votes become delegates
        sorted_delegates = sorted(votes.items(), key=lambda x: -x[1])
        return [d for d, _ in sorted_delegates[:21]]
```

---

## Proof of History (PoH) - Solana

### Core Concept

```
Verifiable Delay Function creates ordered timestamps
```

### PoH Sequence

```rust
struct PoHEntry {
    hash: [u8; 32],      // SHA256(previous_hash)
    num_hashes: u64,      // Iterations since last entry
    transactions: Vec<Tx>, // Optional transactions
}

fn generate_poh(prev_hash: [u8; 32], iterations: u64) -> [u8; 32] {
    let mut hash = prev_hash;
    for _ in 0..iterations {
        hash = sha256(&hash);
    }
    hash
}
```

### Tower BFT (Solana's PoS)

```
Vote lockout doubles with each confirmation
    ↓
Prevents switching forks after deep votes
    ↓
Achieves fast finality without communication overhead
```

---

## Byzantine Fault Tolerance (BFT)

### PBFT (Practical BFT)

```
3-phase protocol: Pre-prepare → Prepare → Commit
Tolerates f faults with 3f + 1 nodes
```

```python
class PBFT:
    def __init__(self, nodes: int):
        self.n = nodes
        self.f = (nodes - 1) // 3  # Max faulty nodes
        self.quorum = 2 * self.f + 1

    def pre_prepare(self, primary: Node, request: Request):
        # Primary broadcasts pre-prepare
        msg = PrePrepare(view, seq, digest(request))
        broadcast(msg)

    def prepare(self, node: Node, pre_prepare: PrePrepare):
        # Nodes broadcast prepare after validating
        if self.validate(pre_prepare):
            broadcast(Prepare(view, seq, digest))

    def commit(self, node: Node, prepares: List[Prepare]):
        # After 2f+1 prepares, broadcast commit
        if len(prepares) >= self.quorum:
            broadcast(Commit(view, seq, digest))

    def execute(self, commits: List[Commit]):
        # After 2f+1 commits, execute request
        if len(commits) >= self.quorum:
            execute_request()
```

### Tendermint BFT

```
Propose → Prevote → Precommit → Commit
    ↓
Instant finality (no forks)
    ↓
Used by Cosmos SDK chains
```

---

## Fork Choice Rules

### Longest Chain (Bitcoin)

```python
def select_chain(chains: List[Chain]) -> Chain:
    return max(chains, key=lambda c: c.total_work)
```

### GHOST (Greedy Heaviest Observed SubTree)

```python
def select_block(block: Block) -> Block:
    # Choose subtree with most attestations
    while block.children:
        block = max(block.children, key=lambda b: count_attestations(b))
    return block
```

### LMD GHOST (Latest Message Driven)

```python
def lmd_ghost(validators: List[Validator], genesis: Block) -> Block:
    head = genesis
    while True:
        children = get_children(head)
        if not children:
            return head

        # Count latest votes for each child
        votes = {child: 0 for child in children}
        for v in validators:
            latest_vote = get_latest_vote(v)
            for child in children:
                if is_ancestor(child, latest_vote.block):
                    votes[child] += v.effective_balance

        head = max(votes.items(), key=lambda x: x[1])[0]
```

---

## Finality

### Probabilistic Finality (Bitcoin)

```
Probability of reversal decreases exponentially with confirmations
    ↓
6 confirmations ≈ 99.9% finality
```

### Economic Finality (Ethereum)

```
After 2 epochs:
- 2/3 validators attested
- Reverting requires burning 1/3 of total stake
```

### Instant Finality (Tendermint)

```
Block finalized when 2/3+ prevotes and precommits received
No possibility of reversal
```

---

## Comparison

| Property | PoW | PoS | BFT |
|----------|-----|-----|-----|
| Finality | Probabilistic | Economic | Instant |
| Participation | Permissionless | Staked | Permissioned |
| Energy | High | Low | Low |
| Decentralization | High | Medium | Lower |
| Throughput | Low | Medium | High |
| Latency | High | Medium | Low |
