# Storage & State Management

Blockchain storage architecture, databases, and memory management.

## Storage Layers

```
┌─────────────────────────────────────────┐
│           Application State             │
│     (Accounts, Contracts, UTXOs)        │
├─────────────────────────────────────────┤
│           State Database                 │
│     (LevelDB, RocksDB, MDBX)            │
├─────────────────────────────────────────┤
│           Block Storage                  │
│        (Flat files, DB)                  │
├─────────────────────────────────────────┤
│           File System                    │
│           (SSD/NVMe)                     │
└─────────────────────────────────────────┘
```

---

## Database Choices

### LevelDB

```
Used by: Bitcoin Core, Geth (historical)
Type: LSM Tree
Pros: Simple, reliable
Cons: Single writer, limited compression
```

### RocksDB

```
Used by: Solana
Type: LSM Tree (optimized)
Pros: Better compression, parallel compaction
Cons: Complex tuning
```

```cpp
// RocksDB configuration example
rocksdb::Options options;
options.create_if_missing = true;
options.compression = rocksdb::kLZ4Compression;
options.max_open_files = 5000;
options.write_buffer_size = 256 * 1024 * 1024;  // 256MB
options.max_write_buffer_number = 4;
options.target_file_size_base = 256 * 1024 * 1024;
options.max_background_compactions = 4;
options.max_background_flushes = 2;
```

### MDBX (Lightning Memory-Mapped DB)

```
Used by: Erigon (Ethereum)
Type: B+ Tree
Pros: Memory-mapped, ACID, fast reads
Cons: Write amplification
```

### Comparison

| Feature | LevelDB | RocksDB | MDBX |
|---------|---------|---------|------|
| Read | Good | Good | Excellent |
| Write | Good | Excellent | Good |
| Space | Large | Compact | Medium |
| Memory | Low | High | Configurable |
| Concurrency | Limited | Good | Excellent |

---

## State Storage Patterns

### UTXO Model (Bitcoin)

```python
class ChainState:
    def __init__(self, db_path: str):
        self.db = plyvel.DB(db_path)

    def get_utxo(self, outpoint: bytes) -> Optional[UTXO]:
        # Key: 'u' + txid + vout
        key = b'u' + outpoint
        data = self.db.get(key)
        return UTXO.deserialize(data) if data else None

    def put_utxo(self, outpoint: bytes, utxo: UTXO):
        key = b'u' + outpoint
        self.db.put(key, utxo.serialize())

    def delete_utxo(self, outpoint: bytes):
        key = b'u' + outpoint
        self.db.delete(key)

    def apply_block(self, block: Block, batch: WriteBatch):
        for tx in block.transactions:
            for inp in tx.inputs:
                batch.delete(b'u' + inp.outpoint)
            for i, out in enumerate(tx.outputs):
                outpoint = tx.txid + i.to_bytes(4, 'little')
                batch.put(b'u' + outpoint, out.serialize())
        self.db.write(batch)
```

### Account Model (Ethereum)

```python
class StateDB:
    def __init__(self, db, root: bytes):
        self.db = db
        self.trie = MPT(db, root)
        self.storage_tries: Dict[bytes, MPT] = {}

    def get_account(self, address: bytes) -> Account:
        data = self.trie.get(keccak256(address))
        return Account.from_rlp(data) if data else Account.empty()

    def set_account(self, address: bytes, account: Account):
        self.trie.put(keccak256(address), account.to_rlp())

    def get_storage(self, address: bytes, key: bytes) -> bytes:
        account = self.get_account(address)
        storage_trie = self._get_storage_trie(address, account.storage_root)
        return storage_trie.get(keccak256(key)) or bytes(32)

    def set_storage(self, address: bytes, key: bytes, value: bytes):
        account = self.get_account(address)
        storage_trie = self._get_storage_trie(address, account.storage_root)
        storage_trie.put(keccak256(key), value)
        account.storage_root = storage_trie.root_hash()
        self.set_account(address, account)

    def commit(self) -> bytes:
        """Commit all changes and return new state root"""
        for trie in self.storage_tries.values():
            trie.commit()
        self.trie.commit()
        return self.trie.root_hash()
```

---

## Block Storage

### Flat Files (Bitcoin)

```
~/.bitcoin/blocks/
├── blk00000.dat   # Raw blocks (up to 128MB each)
├── blk00001.dat
├── ...
├── rev00000.dat   # Undo data for reorgs
└── index/         # LevelDB index
```

```python
class BlockStore:
    MAX_FILE_SIZE = 128 * 1024 * 1024  # 128MB

    def __init__(self, path: str):
        self.path = path
        self.current_file = 0
        self.current_pos = 0

    def write_block(self, block: Block) -> Tuple[int, int]:
        data = block.serialize()
        size = len(data)

        # Roll to new file if needed
        if self.current_pos + size > self.MAX_FILE_SIZE:
            self.current_file += 1
            self.current_pos = 0

        file_path = f"{self.path}/blk{self.current_file:05d}.dat"
        with open(file_path, 'ab') as f:
            f.write(struct.pack('<I', size))  # Size prefix
            f.write(data)

        pos = self.current_pos
        self.current_pos += size + 4
        return (self.current_file, pos)

    def read_block(self, file_num: int, pos: int) -> Block:
        file_path = f"{self.path}/blk{file_num:05d}.dat"
        with open(file_path, 'rb') as f:
            f.seek(pos)
            size = struct.unpack('<I', f.read(4))[0]
            data = f.read(size)
        return Block.deserialize(data)
```

---

## Memory Management

### Mempool/TxPool

```python
class Mempool:
    def __init__(self, max_size_bytes: int = 300 * 1024 * 1024):
        self.max_size = max_size_bytes
        self.current_size = 0
        self.txs: Dict[bytes, Transaction] = {}
        self.fee_sorted: SortedList = SortedList(key=lambda x: -x.fee_rate)

    def add(self, tx: Transaction) -> bool:
        size = tx.size()

        # Evict low-fee txs if needed
        while self.current_size + size > self.max_size:
            if not self._evict_lowest():
                return False

        self.txs[tx.txid] = tx
        self.fee_sorted.add(tx)
        self.current_size += size
        return True

    def _evict_lowest(self) -> bool:
        if not self.fee_sorted:
            return False
        lowest = self.fee_sorted.pop()
        del self.txs[lowest.txid]
        self.current_size -= lowest.size()
        return True
```

### State Cache

```python
class StateCache:
    def __init__(self, db, max_entries: int = 100000):
        self.db = db
        self.max_entries = max_entries
        self.cache: LRUCache = LRUCache(max_entries)
        self.dirty: Set[bytes] = set()

    def get(self, key: bytes) -> Optional[bytes]:
        if key in self.cache:
            return self.cache[key]

        value = self.db.get(key)
        if value:
            self.cache[key] = value
        return value

    def put(self, key: bytes, value: bytes):
        self.cache[key] = value
        self.dirty.add(key)

    def flush(self):
        batch = self.db.write_batch()
        for key in self.dirty:
            value = self.cache.get(key)
            if value is not None:
                batch.put(key, value)
        batch.write()
        self.dirty.clear()
```

---

## Pruning Strategies

### Bitcoin Pruning

```ini
# bitcoin.conf
prune=550  # Keep last 550 MB of blocks

# Keeps:
# - Block headers (always)
# - UTXO set (always)
# - Recent blocks for reorg
```

### Ethereum State Pruning

```bash
# Geth offline pruning
geth snapshot prune-state --datadir /data/geth

# Keeps only current state, removes old state tries
# Saves: ~200GB+
```

### Archive vs Full Node

| Type | State History | Block History | Size |
|------|---------------|---------------|------|
| Full | Current only | All | ~1TB |
| Pruned | Current only | Recent | ~550MB |
| Archive | All | All | ~14TB+ |

---

## Performance Optimization

### Write Batching

```python
# BAD: Individual writes
for tx in block.transactions:
    db.put(key, value)

# GOOD: Batch writes
batch = db.write_batch()
for tx in block.transactions:
    batch.put(key, value)
batch.write()  # Single atomic write
```

### Prefetching

```python
# Parallel account prefetch
async def prefetch_accounts(addresses: List[bytes]):
    tasks = [fetch_account(addr) for addr in addresses]
    await asyncio.gather(*tasks)
```

### Memory-Mapped I/O

```python
import mmap

# Memory-map block file for fast reads
with open(block_file, 'rb') as f:
    mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    # Direct memory access, no syscalls
    data = mm[offset:offset+size]
```

---

## Disk Requirements

| Chain | Full Node | Archive Node |
|-------|-----------|--------------|
| Bitcoin | ~600 GB | ~600 GB |
| Ethereum | ~1 TB | ~14 TB+ |
| Solana | ~500 GB | ~2 TB+ |

### I/O Requirements

```
Bitcoin: ~10 MB/s sustained
Ethereum: ~50 MB/s sustained
Solana: ~300 MB/s sustained (NVMe required)
```
