# Blockchain Data Structures

Core data structures used in blockchain systems.

## Block Structure

### Bitcoin Block

```
┌─────────────────────────────────────┐
│           Block Header (80 bytes)    │
├─────────────────────────────────────┤
│ Version        (4 bytes)            │
│ Previous Hash  (32 bytes)           │
│ Merkle Root    (32 bytes)           │
│ Timestamp      (4 bytes)            │
│ Difficulty     (4 bytes)            │
│ Nonce          (4 bytes)            │
├─────────────────────────────────────┤
│           Transaction Count          │
├─────────────────────────────────────┤
│           Transactions               │
│ ┌─────────────────────────────────┐ │
│ │ Coinbase TX (mining reward)    │ │
│ ├─────────────────────────────────┤ │
│ │ TX 1                           │ │
│ ├─────────────────────────────────┤ │
│ │ TX 2                           │ │
│ ├─────────────────────────────────┤ │
│ │ ...                            │ │
│ └─────────────────────────────────┘ │
└─────────────────────────────────────┘
```

```python
@dataclass
class BlockHeader:
    version: int           # 4 bytes
    prev_block: bytes      # 32 bytes
    merkle_root: bytes     # 32 bytes
    timestamp: int         # 4 bytes
    bits: int              # 4 bytes (difficulty target)
    nonce: int             # 4 bytes

    def hash(self) -> bytes:
        data = struct.pack('<I32s32sIII',
            self.version, self.prev_block, self.merkle_root,
            self.timestamp, self.bits, self.nonce)
        return sha256(sha256(data))
```

### Ethereum Block

```python
@dataclass
class EthBlock:
    # Header
    parent_hash: bytes         # 32 bytes
    uncle_hash: bytes          # 32 bytes
    coinbase: bytes            # 20 bytes (miner/validator)
    state_root: bytes          # 32 bytes
    tx_root: bytes             # 32 bytes
    receipts_root: bytes       # 32 bytes
    logs_bloom: bytes          # 256 bytes
    difficulty: int            # (PoW) or 0 (PoS)
    number: int                # Block height
    gas_limit: int
    gas_used: int
    timestamp: int
    extra_data: bytes          # Max 32 bytes
    mix_hash: bytes            # 32 bytes
    nonce: bytes               # 8 bytes
    base_fee_per_gas: int      # EIP-1559

    # Body
    transactions: List[Transaction]
    uncles: List[BlockHeader]
    withdrawals: List[Withdrawal]  # Post-Shanghai
```

---

## Merkle Tree

### Standard Merkle Tree

```
                    Root
                   /    \
                 H12      H34
                /   \    /   \
              H1    H2  H3    H4
              |     |   |     |
             TX1   TX2 TX3   TX4
```

```python
def merkle_root(txs: List[bytes]) -> bytes:
    if not txs:
        return bytes(32)
    if len(txs) == 1:
        return txs[0]

    # Pad to even length
    if len(txs) % 2 == 1:
        txs.append(txs[-1])

    # Hash pairs
    next_level = []
    for i in range(0, len(txs), 2):
        combined = txs[i] + txs[i + 1]
        next_level.append(sha256(combined))

    return merkle_root(next_level)

def merkle_proof(txs: List[bytes], index: int) -> List[Tuple[bytes, bool]]:
    """Generate proof for tx at index"""
    proof = []
    n = len(txs)

    while n > 1:
        if n % 2 == 1:
            txs.append(txs[-1])
            n += 1

        sibling_index = index ^ 1  # XOR to get sibling
        is_right = index % 2 == 0
        proof.append((txs[sibling_index], is_right))

        # Move to next level
        txs = [sha256(txs[i] + txs[i+1]) for i in range(0, n, 2)]
        index //= 2
        n //= 2

    return proof

def verify_proof(leaf: bytes, proof: List[Tuple[bytes, bool]], root: bytes) -> bool:
    current = leaf
    for sibling, is_right in proof:
        if is_right:
            current = sha256(current + sibling)
        else:
            current = sha256(sibling + current)
    return current == root
```

### Merkle Patricia Trie (Ethereum)

```
State Trie for key-value storage:
Key: keccak256(address) → hex nibbles
Value: RLP-encoded account

Node Types:
1. Empty Node: null
2. Leaf Node: [encoded_path, value]
3. Extension Node: [encoded_path, child_hash]
4. Branch Node: [child0, child1, ..., child15, value]
```

```python
class MPT:
    def __init__(self):
        self.root = None
        self.db = {}

    def get(self, key: bytes) -> Optional[bytes]:
        path = bytes_to_nibbles(keccak256(key))
        return self._get(self.root, path)

    def put(self, key: bytes, value: bytes):
        path = bytes_to_nibbles(keccak256(key))
        self.root = self._put(self.root, path, value)

    def root_hash(self) -> bytes:
        return self._hash(self.root)

    def get_proof(self, key: bytes) -> List[bytes]:
        """Generate Merkle proof for key"""
        path = bytes_to_nibbles(keccak256(key))
        proof = []
        self._collect_proof(self.root, path, proof)
        return proof
```

---

## UTXO Set (Bitcoin)

```python
@dataclass
class UTXO:
    txid: bytes        # 32 bytes
    vout: int          # Output index
    value: int         # Satoshis
    script_pubkey: bytes

class UTXOSet:
    def __init__(self):
        self.utxos: Dict[Tuple[bytes, int], UTXO] = {}

    def add(self, utxo: UTXO):
        key = (utxo.txid, utxo.vout)
        self.utxos[key] = utxo

    def spend(self, txid: bytes, vout: int) -> Optional[UTXO]:
        key = (txid, vout)
        return self.utxos.pop(key, None)

    def get(self, txid: bytes, vout: int) -> Optional[UTXO]:
        return self.utxos.get((txid, vout))

    def apply_block(self, block: Block):
        for tx in block.transactions:
            # Remove spent UTXOs
            for inp in tx.inputs:
                self.spend(inp.txid, inp.vout)
            # Add new UTXOs
            for i, out in enumerate(tx.outputs):
                self.add(UTXO(tx.hash(), i, out.value, out.script_pubkey))
```

---

## Transaction Structures

### Bitcoin Transaction

```
┌─────────────────────────────────────┐
│ Version (4 bytes)                   │
├─────────────────────────────────────┤
│ Marker (1 byte) - SegWit only       │
│ Flag (1 byte) - SegWit only         │
├─────────────────────────────────────┤
│ Input Count (VarInt)                │
├─────────────────────────────────────┤
│ Inputs                              │
│ ┌─────────────────────────────────┐ │
│ │ Previous TXID (32 bytes)       │ │
│ │ Previous Vout (4 bytes)        │ │
│ │ ScriptSig Length (VarInt)      │ │
│ │ ScriptSig                      │ │
│ │ Sequence (4 bytes)             │ │
│ └─────────────────────────────────┘ │
├─────────────────────────────────────┤
│ Output Count (VarInt)               │
├─────────────────────────────────────┤
│ Outputs                             │
│ ┌─────────────────────────────────┐ │
│ │ Value (8 bytes, satoshis)      │ │
│ │ ScriptPubKey Length (VarInt)   │ │
│ │ ScriptPubKey                   │ │
│ └─────────────────────────────────┘ │
├─────────────────────────────────────┤
│ Witness Data (SegWit only)          │
├─────────────────────────────────────┤
│ Locktime (4 bytes)                  │
└─────────────────────────────────────┘
```

### Ethereum Transaction (EIP-1559)

```python
@dataclass
class Transaction:
    chain_id: int
    nonce: int
    max_priority_fee_per_gas: int  # Tip to validator
    max_fee_per_gas: int           # Max total fee
    gas_limit: int
    to: Optional[bytes]            # None for contract creation
    value: int                     # Wei
    data: bytes
    access_list: List[Tuple[bytes, List[bytes]]]
    v: int                         # Signature
    r: int
    s: int

    def hash(self) -> bytes:
        # EIP-2718 typed transaction
        return keccak256(b'\x02' + rlp.encode([
            self.chain_id, self.nonce,
            self.max_priority_fee_per_gas, self.max_fee_per_gas,
            self.gas_limit, self.to, self.value,
            self.data, self.access_list
        ]))
```

---

## Bloom Filter

Used for efficient log searching in Ethereum.

```python
class BloomFilter:
    def __init__(self, size: int = 2048):
        self.size = size
        self.bits = bitarray(size)
        self.bits.setall(0)

    def add(self, item: bytes):
        for i in range(3):
            h = keccak256(item + bytes([i]))
            index = int.from_bytes(h[:2], 'big') % self.size
            self.bits[index] = 1

    def contains(self, item: bytes) -> bool:
        for i in range(3):
            h = keccak256(item + bytes([i]))
            index = int.from_bytes(h[:2], 'big') % self.size
            if not self.bits[index]:
                return False
        return True  # Might be false positive

    @staticmethod
    def from_logs(logs: List[Log]) -> 'BloomFilter':
        bloom = BloomFilter()
        for log in logs:
            bloom.add(log.address)
            for topic in log.topics:
                bloom.add(topic)
        return bloom
```

---

## Account State (Ethereum)

```python
@dataclass
class Account:
    nonce: int           # Transaction count
    balance: int         # Wei
    storage_root: bytes  # Merkle root of storage trie
    code_hash: bytes     # keccak256(code)

    def is_contract(self) -> bool:
        return self.code_hash != EMPTY_CODE_HASH

    def rlp_encode(self) -> bytes:
        return rlp.encode([
            self.nonce,
            self.balance,
            self.storage_root,
            self.code_hash
        ])
```

---

## Solana Account Model

```rust
struct Account {
    lamports: u64,           // Balance
    data: Vec<u8>,           // Arbitrary data
    owner: Pubkey,           // Program that owns this account
    executable: bool,        // Is this a program?
    rent_epoch: u64,         // Rent tracking
}

// Accounts are owned by programs
// Data layout is program-defined
// Max size: 10 MB
```
