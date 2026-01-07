# P2P Networking

Peer-to-peer network protocols and implementations in blockchain.

## Network Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Application Layer                     │
│              (Transactions, Blocks, State)               │
├─────────────────────────────────────────────────────────┤
│                    Protocol Layer                        │
│         (Bitcoin Protocol, DevP2P, libp2p)               │
├─────────────────────────────────────────────────────────┤
│                    Transport Layer                       │
│              (TCP, QUIC, WebSocket, WebRTC)              │
├─────────────────────────────────────────────────────────┤
│                    Network Layer                         │
│                 (IPv4, IPv6, Tor, I2P)                   │
└─────────────────────────────────────────────────────────┘
```

---

## Node Discovery

### DNS Seeds (Bitcoin)

```
seed.bitcoin.sipa.be
dnsseed.bluematt.me
seed.bitcoinstats.com
```

```python
import dns.resolver

def get_peers_from_dns(seed: str) -> List[str]:
    answers = dns.resolver.resolve(seed, 'A')
    return [str(rdata) for rdata in answers]
```

### Kademlia DHT (Ethereum)

```
Node ID: 256-bit hash of public key
Distance: XOR(ID_a, ID_b)

Routing Table:
├── k-bucket 0: nodes with distance 2^0 - 2^1
├── k-bucket 1: nodes with distance 2^1 - 2^2
├── ...
└── k-bucket 255: nodes with distance 2^255 - 2^256
```

```python
class KademliaNode:
    def __init__(self, node_id: bytes):
        self.id = node_id
        self.k = 16  # Bucket size
        self.buckets = [[] for _ in range(256)]

    def distance(self, other_id: bytes) -> int:
        return int.from_bytes(xor(self.id, other_id), 'big')

    def find_closest(self, target: bytes, count: int) -> List[Node]:
        # Return k closest nodes to target
        all_nodes = [n for bucket in self.buckets for n in bucket]
        all_nodes.sort(key=lambda n: self.distance(n.id))
        return all_nodes[:count]

    def lookup(self, target: bytes) -> List[Node]:
        # Iterative lookup
        closest = self.find_closest(target, self.k)
        while True:
            new_nodes = []
            for node in closest:
                response = node.find_node(target)
                new_nodes.extend(response)
            # Update closest, repeat until no improvement
```

### Gossip Protocol (Solana)

```rust
// Cluster Info Gossip
struct ContactInfo {
    pubkey: Pubkey,
    gossip: SocketAddr,     // Gossip protocol
    tvu: SocketAddr,        // Transaction validation
    tpu: SocketAddr,        // Transaction processing
    rpc: SocketAddr,        // RPC endpoint
    shred_version: u16,
}

// Push-Pull Gossip
fn gossip_round(cluster: &ClusterInfo) {
    // Push: Send updates to random peers
    let peers = cluster.random_peers(FANOUT);
    for peer in peers {
        peer.send(cluster.pending_updates());
    }

    // Pull: Request updates from random peers
    let peer = cluster.random_peer();
    let bloom = cluster.make_bloom_filter();
    let updates = peer.pull(bloom);
    cluster.apply_updates(updates);
}
```

---

## Message Propagation

### Flooding (Simple)

```python
def broadcast(message: Message, peers: List[Peer]):
    for peer in peers:
        if message.id not in peer.seen:
            peer.send(message)
```

### Gossip with Epidemic Model

```
Infection probability = 1 - (1 - 1/n)^k
where n = network size, k = fanout

With k = log(n), reaches all nodes in O(log n) rounds
```

### Bitcoin INV/GETDATA

```
Node A                          Node B
   |                               |
   |-------- INV (txid) --------->|
   |                               |
   |<------- GETDATA (txid) ------|
   |                               |
   |-------- TX (full tx) ------->|
```

### Ethereum DevP2P

```
eth/68 Protocol Messages:

Status          - Handshake
NewBlockHashes  - Announce new blocks
Transactions    - Broadcast txs
GetBlockHeaders - Request headers
BlockHeaders    - Response headers
GetBlockBodies  - Request bodies
BlockBodies     - Response bodies
```

---

## libp2p (Modern Standard)

### Core Concepts

```
Multiaddr: /ip4/192.168.1.1/tcp/4001/p2p/QmPeer...
PeerId: Hash of public key
Protocols: /ipfs/kad/1.0.0, /meshsub/1.1.0
```

### Implementation (Rust)

```rust
use libp2p::{
    identity, PeerId, Swarm,
    kad::{Kademlia, KademliaConfig},
    gossipsub::{Gossipsub, GossipsubConfig, MessageAuthenticity},
    noise, yamux, tcp,
};

async fn create_node() -> Result<Swarm<MyBehaviour>> {
    let keypair = identity::Keypair::generate_ed25519();
    let peer_id = PeerId::from(keypair.public());

    // Transport: TCP + Noise encryption + Yamux multiplexing
    let transport = tcp::tokio::Transport::new(tcp::Config::default())
        .upgrade(upgrade::Version::V1)
        .authenticate(noise::Config::new(&keypair)?)
        .multiplex(yamux::Config::default())
        .boxed();

    // Protocols
    let kademlia = Kademlia::new(peer_id, MemoryStore::new(peer_id));
    let gossipsub = Gossipsub::new(
        MessageAuthenticity::Signed(keypair.clone()),
        GossipsubConfig::default(),
    )?;

    let behaviour = MyBehaviour { kademlia, gossipsub };

    Ok(Swarm::with_tokio_executor(transport, behaviour, peer_id))
}
```

### GossipSub (Pub/Sub)

```
Mesh: Connected peers for a topic (D = 6 default)
Fanout: Peers for topics not subscribed (D = 6)

GRAFT  - Request to join mesh
PRUNE  - Remove from mesh
IHAVE  - Announce message IDs
IWANT  - Request messages
```

---

## Transaction Pool (Mempool)

### Bitcoin Mempool

```python
class Mempool:
    def __init__(self, max_size_mb: int = 300):
        self.txs: Dict[TxId, Transaction] = {}
        self.fee_rate_index: SortedList = SortedList()  # For mining priority

    def add(self, tx: Transaction) -> bool:
        if not self.validate(tx):
            return False
        if tx.id in self.txs:
            return False  # Already have it

        self.txs[tx.id] = tx
        self.fee_rate_index.add((tx.fee_rate, tx.id))

        # Evict lowest fee if over limit
        while self.size() > self.max_size:
            self.evict_lowest_fee()

        # Broadcast to peers
        self.broadcast_inv(tx.id)
        return True

    def get_block_template(self, max_weight: int) -> List[Transaction]:
        # Select highest fee transactions
        selected = []
        weight = 0
        for fee_rate, txid in reversed(self.fee_rate_index):
            tx = self.txs[txid]
            if weight + tx.weight <= max_weight:
                selected.append(tx)
                weight += tx.weight
        return selected
```

### Ethereum Mempool (with EIP-1559)

```python
class TxPool:
    def __init__(self):
        self.pending: Dict[Address, List[Tx]] = {}  # Ready to execute
        self.queued: Dict[Address, List[Tx]] = {}   # Future nonce

    def add(self, tx: Transaction) -> bool:
        sender = tx.sender
        expected_nonce = self.get_nonce(sender)

        if tx.nonce == expected_nonce:
            self.pending[sender].append(tx)
            self.promote_queued(sender)
        elif tx.nonce > expected_nonce:
            self.queued[sender].append(tx)
        else:
            return False  # Nonce too low

        return True

    def get_pending(self, base_fee: int) -> List[Tx]:
        # Only txs with max_fee >= base_fee
        return [
            tx for txs in self.pending.values()
            for tx in txs
            if tx.max_fee_per_gas >= base_fee
        ]
```

---

## Network Security

### Eclipse Attack

```
Attacker controls all connections to victim
    ↓
Can censor or manipulate victim's view
    ↓
Mitigations:
- Diverse peer selection
- Outbound connection limits
- Anchor connections
```

### Sybil Attack

```
Attacker creates many fake identities
    ↓
Overwhelms peer discovery
    ↓
Mitigations:
- IP address limits
- Proof of work for joining
- Reputation systems
```

### DoS Protection

```python
class RateLimiter:
    def __init__(self, rate: int, per_seconds: int):
        self.rate = rate
        self.per_seconds = per_seconds
        self.tokens: Dict[PeerId, float] = {}

    def allow(self, peer: PeerId) -> bool:
        now = time.time()
        tokens = self.tokens.get(peer, self.rate)
        tokens = min(self.rate, tokens + (now - self.last_check) * self.rate / self.per_seconds)

        if tokens >= 1:
            self.tokens[peer] = tokens - 1
            return True
        return False
```

---

## Metrics

| Metric | Purpose |
|--------|---------|
| Peer count | Network health |
| Message latency | Propagation speed |
| Bandwidth usage | Resource consumption |
| Connection churn | Network stability |
| Duplicate messages | Gossip efficiency |
