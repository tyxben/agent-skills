# Wallet Development

Wallet architecture, key management, and transaction signing.

## Key Concepts

### HD Wallet (BIP-32/39/44)

```
Mnemonic (12/24 words)
    ↓
Master Seed (512 bits)
    ↓
Master Key (m)
    ↓
Derivation Path
    ↓
Child Keys → Addresses
```

### Derivation Paths

| Chain | Path | Example |
|-------|------|---------|
| Bitcoin | m/84'/0'/0'/0/0 | Native SegWit (bc1q...) |
| Bitcoin | m/86'/0'/0'/0/0 | Taproot (bc1p...) |
| Ethereum | m/44'/60'/0'/0/0 | All EVM chains |
| Solana | m/44'/501'/0'/0' | Ed25519 |

```
m / purpose' / coin_type' / account' / change / address_index
```

## Key Generation

### JavaScript (ethers.js)

```typescript
import { ethers } from 'ethers';

// Generate new wallet
const wallet = ethers.Wallet.createRandom();
console.log('Address:', wallet.address);
console.log('Private Key:', wallet.privateKey);
console.log('Mnemonic:', wallet.mnemonic.phrase);

// From mnemonic
const mnemonic = "word1 word2 ... word12";
const hdNode = ethers.HDNodeWallet.fromPhrase(mnemonic);

// Derive accounts
const path = "m/44'/60'/0'/0/0";
const account0 = hdNode.derivePath(path);

// Multiple accounts
for (let i = 0; i < 10; i++) {
  const account = hdNode.derivePath(`m/44'/60'/0'/0/${i}`);
  console.log(`Account ${i}: ${account.address}`);
}
```

### Rust (Solana)

```rust
use solana_sdk::{
    signature::{Keypair, Signer},
    pubkey::Pubkey,
};
use bip39::{Mnemonic, Language, Seed};

// Generate new keypair
let keypair = Keypair::new();
println!("Public Key: {}", keypair.pubkey());

// From mnemonic
let mnemonic = Mnemonic::from_phrase("word1 word2 ...", Language::English)?;
let seed = Seed::new(&mnemonic, "");
let keypair = Keypair::from_seed(seed.as_bytes())?;
```

### Python

```python
from eth_account import Account
from mnemonic import Mnemonic

# Generate mnemonic
mnemo = Mnemonic("english")
words = mnemo.generate(strength=128)  # 12 words

# Derive key
Account.enable_unaudited_hdwallet_features()
account = Account.from_mnemonic(words)
print(f"Address: {account.address}")
print(f"Private Key: {account.key.hex()}")
```

## Transaction Signing

### Ethereum

```typescript
import { ethers } from 'ethers';

const provider = new ethers.JsonRpcProvider(RPC_URL);
const wallet = new ethers.Wallet(PRIVATE_KEY, provider);

// Sign and send transaction
const tx = await wallet.sendTransaction({
  to: recipient,
  value: ethers.parseEther("0.1"),
  gasLimit: 21000,
});
await tx.wait();

// Sign message
const message = "Hello, World!";
const signature = await wallet.signMessage(message);

// Sign typed data (EIP-712)
const domain = {
  name: 'MyApp',
  version: '1',
  chainId: 1,
  verifyingContract: '0x...',
};
const types = {
  Order: [
    { name: 'maker', type: 'address' },
    { name: 'amount', type: 'uint256' },
  ],
};
const value = { maker: wallet.address, amount: 100 };
const signature = await wallet.signTypedData(domain, types, value);
```

### Solana

```typescript
import {
  Connection,
  Keypair,
  Transaction,
  SystemProgram,
  sendAndConfirmTransaction,
} from '@solana/web3.js';

const connection = new Connection(RPC_URL);
const payer = Keypair.fromSecretKey(secretKey);

// Create and sign transaction
const transaction = new Transaction().add(
  SystemProgram.transfer({
    fromPubkey: payer.publicKey,
    toPubkey: recipient,
    lamports: 1_000_000_000, // 1 SOL
  })
);

const signature = await sendAndConfirmTransaction(connection, transaction, [payer]);
```

### Bitcoin (PSBT)

```typescript
import * as bitcoin from 'bitcoinjs-lib';
import { ECPairFactory } from 'ecpair';
import * as ecc from 'tiny-secp256k1';

const ECPair = ECPairFactory(ecc);

// Create and sign PSBT
const psbt = new bitcoin.Psbt({ network: bitcoin.networks.bitcoin });

psbt.addInput({
  hash: txid,
  index: vout,
  witnessUtxo: { script, value },
});

psbt.addOutput({
  address: recipient,
  value: amount,
});

const keyPair = ECPair.fromWIF(privateKeyWIF);
psbt.signInput(0, keyPair);
psbt.finalizeAllInputs();

const tx = psbt.extractTransaction();
const txHex = tx.toHex();
```

## Wallet Connection (DApp)

### Ethereum (wagmi/viem)

```typescript
import { createConfig, http } from 'wagmi';
import { mainnet } from 'wagmi/chains';
import { injected, walletConnect } from 'wagmi/connectors';

const config = createConfig({
  chains: [mainnet],
  connectors: [
    injected(),
    walletConnect({ projectId: 'YOUR_PROJECT_ID' }),
  ],
  transports: {
    [mainnet.id]: http(),
  },
});

// In component
import { useConnect, useAccount, useSignMessage } from 'wagmi';

function App() {
  const { connect, connectors } = useConnect();
  const { address, isConnected } = useAccount();
  const { signMessage } = useSignMessage();

  return (
    <button onClick={() => connect({ connector: connectors[0] })}>
      Connect
    </button>
  );
}
```

### Solana (wallet-adapter)

```typescript
import { WalletAdapterNetwork } from '@solana/wallet-adapter-base';
import { PhantomWalletAdapter } from '@solana/wallet-adapter-phantom';
import { ConnectionProvider, WalletProvider } from '@solana/wallet-adapter-react';

const network = WalletAdapterNetwork.Mainnet;
const wallets = [new PhantomWalletAdapter()];

function App() {
  return (
    <ConnectionProvider endpoint={RPC_URL}>
      <WalletProvider wallets={wallets} autoConnect>
        <YourApp />
      </WalletProvider>
    </ConnectionProvider>
  );
}
```

## Security Best Practices

### Key Storage

| Method | Security | Use Case |
|--------|----------|----------|
| Hardware wallet | Highest | Large holdings |
| Encrypted keystore | High | Server-side |
| Environment variable | Medium | Development |
| Memory only | Medium | Ephemeral |
| Plain text | DO NOT USE | Never |

### Keystore (Ethereum)

```typescript
import { ethers } from 'ethers';

// Encrypt to keystore
const wallet = ethers.Wallet.createRandom();
const keystore = await wallet.encrypt(password);

// Decrypt from keystore
const decrypted = await ethers.Wallet.fromEncryptedJson(keystore, password);
```

### Never

- Store private keys in code
- Log private keys or mnemonics
- Transmit keys over network (unencrypted)
- Use deterministic keys without proper derivation
- Reuse keys across different chains

## Multi-Signature

### Ethereum (Gnosis Safe)

```typescript
import Safe from '@safe-global/protocol-kit';

const safe = await Safe.create({
  ethAdapter,
  safeAddress: SAFE_ADDRESS,
});

// Create transaction
const safeTransaction = await safe.createTransaction({
  safeTransactionData: {
    to: recipient,
    value: amount,
    data: '0x',
  },
});

// Sign
const signedTx = await safe.signTransaction(safeTransaction);

// Execute (when threshold reached)
const executeTx = await safe.executeTransaction(signedTx);
```

### Solana (Squads)

```typescript
import Squads from '@sqds/sdk';

const squads = Squads.devnet(wallet);

// Create multisig
const multisig = await squads.createMultisig(
  threshold,
  createKey,
  members
);

// Create transaction
const tx = await squads.createTransaction(multisig, 1);

// Add instruction and vote
await squads.addInstruction(tx, instruction);
await squads.approveTransaction(tx);
await squads.executeTransaction(tx);
```

## Address Formats

| Chain | Format | Example |
|-------|--------|---------|
| Bitcoin Legacy | P2PKH | 1A1zP1... |
| Bitcoin SegWit | P2WPKH | bc1q... |
| Bitcoin Taproot | P2TR | bc1p... |
| Ethereum | Hex | 0x... |
| Solana | Base58 | So1ana... |
