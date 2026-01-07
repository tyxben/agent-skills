# Bitcoin Development

Bitcoin, Ordinals, and Runes development guidelines.

## Ecosystem Overview

| Protocol | Purpose | Standard |
|----------|---------|----------|
| Ordinals | NFT inscriptions | BIP-? (Casey) |
| BRC-20 | Fungible tokens (JSON inscriptions) | Community |
| Runes | Fungible tokens (OP_RETURN based) | Casey Rodarmor |
| RGB | Smart contracts (off-chain) | LNP/BP |
| Lightning | Payment channels | BOLT specs |

## Tech Stack

| Component | Tool |
|-----------|------|
| Node | Bitcoin Core / btcd |
| Ordinals | ord |
| Indexer | ord / custom |
| Wallet | Xverse, Unisat, Leather |
| Library | bitcoinjs-lib, ord-sdk |

## Ordinals

### Installation

```bash
# Install ord
curl --proto '=https' --tlsv1.2 -fsLS https://ordinals.com/install.sh | bash -s

# Or from source
git clone https://github.com/ordinals/ord.git
cd ord
cargo build --release
```

### Basic Commands

```bash
# Create wallet
ord wallet create

# Get receive address
ord wallet receive

# Check balance
ord wallet balance

# Inscribe file
ord wallet inscribe --fee-rate 10 --file image.png

# Inscribe with metadata
ord wallet inscribe --fee-rate 10 --file data.json --json-metadata '{"name": "My NFT"}'

# List inscriptions
ord wallet inscriptions

# Send inscription
ord wallet send --fee-rate 10 <address> <inscription-id>
```

### Inscription Structure

```
Inscription = Envelope(
    content_type: MIME type,
    body: raw bytes,
    metadata: optional CBOR
)
```

Example inscription reveal transaction:
```
OP_FALSE
OP_IF
  OP_PUSH "ord"
  OP_PUSH 1 (content type tag)
  OP_PUSH "image/png"
  OP_PUSH 0 (body tag)
  OP_PUSH <image bytes>
OP_ENDIF
```

## BRC-20

### Token Operations

**Deploy:**
```json
{
  "p": "brc-20",
  "op": "deploy",
  "tick": "ordi",
  "max": "21000000",
  "lim": "1000"
}
```

**Mint:**
```json
{
  "p": "brc-20",
  "op": "mint",
  "tick": "ordi",
  "amt": "1000"
}
```

**Transfer:**
```json
{
  "p": "brc-20",
  "op": "transfer",
  "tick": "ordi",
  "amt": "100"
}
```

### Inscribe BRC-20

```bash
# Create the JSON file
echo '{"p":"brc-20","op":"mint","tick":"ordi","amt":"1000"}' > mint.json

# Inscribe
ord wallet inscribe --fee-rate 20 --file mint.json --content-type "text/plain;charset=utf-8"
```

## Runes

### Protocol Overview

Runes use OP_RETURN for token operations, more efficient than BRC-20:

```
OP_RETURN
OP_PUSH 'R' (Rune protocol identifier)
OP_PUSH <encoded data>
```

### Runestone Structure

```rust
struct Runestone {
    edicts: Vec<Edict>,      // Transfer instructions
    etching: Option<Etching>, // New rune creation
    mint: Option<RuneId>,     // Mint existing rune
    pointer: Option<u32>,     // Default output
}

struct Edict {
    id: RuneId,
    amount: u128,
    output: u32,
}

struct Etching {
    divisibility: Option<u8>,
    premine: Option<u128>,
    rune: Option<Rune>,
    spacers: Option<u32>,
    symbol: Option<char>,
    terms: Option<Terms>,
}
```

### Rune Commands

```bash
# Etch new rune
ord wallet etch --fee-rate 10 --rune "MYTOKEN" --divisibility 8 --supply 21000000

# Mint rune
ord wallet mint --fee-rate 10 --rune "MYTOKEN"

# Send runes
ord wallet send --fee-rate 10 <address> <amount>:<rune>
```

## PSBT (Partially Signed Bitcoin Transactions)

### Using bitcoinjs-lib

```typescript
import * as bitcoin from 'bitcoinjs-lib';
import { ECPairFactory } from 'ecpair';
import * as ecc from 'tiny-secp256k1';

const ECPair = ECPairFactory(ecc);
bitcoin.initEccLib(ecc);

// Create PSBT
const psbt = new bitcoin.Psbt({ network: bitcoin.networks.bitcoin });

// Add input
psbt.addInput({
  hash: 'txid...',
  index: 0,
  witnessUtxo: {
    script: Buffer.from('...'),
    value: 10000,
  },
});

// Add output
psbt.addOutput({
  address: 'bc1q...',
  value: 5000,
});

// Sign
const keyPair = ECPair.fromWIF('...');
psbt.signInput(0, keyPair);

// Finalize and extract
psbt.finalizeAllInputs();
const tx = psbt.extractTransaction();
const txHex = tx.toHex();
```

### Ordinal-aware PSBT

```typescript
// When dealing with ordinals, track satoshi positions
interface OrdinalUtxo {
  txid: string;
  vout: number;
  value: number;
  inscriptionId?: string;
  offset?: number; // Satoshi offset of inscription
}

// Never split inscription UTXOs incorrectly
function createOrdinalTransfer(
  inscriptionUtxo: OrdinalUtxo,
  destination: string,
  feeRate: number
) {
  const psbt = new bitcoin.Psbt({ network: bitcoin.networks.bitcoin });

  // Add inscription input first (important for sat tracking)
  psbt.addInput({
    hash: inscriptionUtxo.txid,
    index: inscriptionUtxo.vout,
    witnessUtxo: { ... },
  });

  // Inscription goes to first output
  psbt.addOutput({
    address: destination,
    value: 546, // Dust limit for ordinals
  });

  // Add fee-paying inputs and change...
}
```

## Security Considerations

### Bitcoin-specific

- [ ] Never expose private keys
- [ ] Validate all inputs before signing
- [ ] Check fee rates against current mempool
- [ ] Preserve inscription sat positions
- [ ] Handle RBF (Replace-By-Fee) correctly
- [ ] Verify change addresses

### Ordinals/Runes

- [ ] Verify inscription content before inscribing
- [ ] Check rune etching parameters
- [ ] Validate BRC-20 JSON format
- [ ] Consider parent-child inscriptions
- [ ] Handle curse inscriptions appropriately

## Fee Estimation

```bash
# Check mempool fees
curl -s https://mempool.space/api/v1/fees/recommended

# Response:
# {"fastestFee":20,"halfHourFee":15,"hourFee":10,"economyFee":5,"minimumFee":1}
```

| Priority | Target | When to use |
|----------|--------|-------------|
| Fastest | Next block | Time-sensitive |
| Half Hour | 3 blocks | Normal |
| Hour | 6 blocks | Not urgent |
| Economy | 12+ blocks | Can wait |

## Useful APIs

| Service | Purpose | URL |
|---------|---------|-----|
| Mempool.space | Explorer, fees | mempool.space/api |
| Ordinals.com | Inscription explorer | ordinals.com |
| Hiro | Ordinals API | api.hiro.so |
| BestInSlot | BRC-20 data | api.bestinslot.xyz |
