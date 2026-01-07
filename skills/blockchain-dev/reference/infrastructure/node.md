# Node Operations

Blockchain node deployment, configuration, and management.

## Node Types

| Type | Purpose | Storage | Use Case |
|------|---------|---------|----------|
| Full Node | Complete blockchain state | High | RPC, validation |
| Archive Node | Full + historical states | Very High | Indexing, forensics |
| Light Node | Headers only | Low | Mobile, lightweight |
| Validator | Block production | Medium-High | Staking, consensus |

---

## Bitcoin Core

### Installation

```bash
# Ubuntu
sudo apt-get update
sudo apt-get install bitcoind

# Or download from bitcoin.org
wget https://bitcoin.org/bin/bitcoin-core-26.0/bitcoin-26.0-x86_64-linux-gnu.tar.gz
tar -xzf bitcoin-26.0-x86_64-linux-gnu.tar.gz
sudo install -m 0755 -o root -g root -t /usr/local/bin bitcoin-26.0/bin/*
```

### Configuration

```ini
# ~/.bitcoin/bitcoin.conf

# Network
server=1
daemon=1
txindex=1

# RPC
rpcuser=your_username
rpcpassword=your_secure_password
rpcallowip=127.0.0.1
rpcport=8332

# Performance
dbcache=4096
maxmempool=512

# Pruning (optional, saves space)
# prune=550  # Keep last 550 MB

# Connections
maxconnections=125
listen=1
```

### Commands

```bash
# Start
bitcoind -daemon

# Check status
bitcoin-cli getblockchaininfo
bitcoin-cli getnetworkinfo
bitcoin-cli getmempoolinfo

# Sync progress
bitcoin-cli getblockcount

# Stop
bitcoin-cli stop
```

### Systemd Service

```ini
# /etc/systemd/system/bitcoind.service
[Unit]
Description=Bitcoin daemon
After=network.target

[Service]
Type=forking
User=bitcoin
Group=bitcoin
ExecStart=/usr/local/bin/bitcoind -daemon -conf=/home/bitcoin/.bitcoin/bitcoin.conf
ExecStop=/usr/local/bin/bitcoin-cli stop
Restart=on-failure
TimeoutStopSec=120

[Install]
WantedBy=multi-user.target
```

---

## Ethereum (Geth + Consensus Client)

### Execution Client (Geth)

```bash
# Install
sudo add-apt-repository -y ppa:ethereum/ethereum
sudo apt-get update
sudo apt-get install geth

# Or download binary
wget https://gethstore.blob.core.windows.net/builds/geth-linux-amd64-1.13.x.tar.gz
```

### Configuration

```bash
# Start Geth
geth \
  --mainnet \
  --http \
  --http.addr 0.0.0.0 \
  --http.port 8545 \
  --http.api eth,net,web3,engine \
  --http.vhosts "*" \
  --ws \
  --ws.addr 0.0.0.0 \
  --ws.port 8546 \
  --authrpc.addr localhost \
  --authrpc.port 8551 \
  --authrpc.vhosts localhost \
  --authrpc.jwtsecret /path/to/jwt.hex \
  --datadir /data/geth \
  --syncmode snap \
  --cache 8192
```

### Consensus Client (Lighthouse)

```bash
# Install
curl https://sh.rustup.rs -sSf | sh
git clone https://github.com/sigp/lighthouse.git
cd lighthouse
make

# Run beacon node
lighthouse bn \
  --network mainnet \
  --execution-endpoint http://localhost:8551 \
  --execution-jwt /path/to/jwt.hex \
  --checkpoint-sync-url https://mainnet.checkpoint.sigp.io \
  --http \
  --http-address 0.0.0.0
```

### JWT Secret

```bash
# Generate JWT secret (shared between execution and consensus)
openssl rand -hex 32 > /path/to/jwt.hex
chmod 600 /path/to/jwt.hex
```

---

## Solana

### Installation

```bash
# Install solana-cli
sh -c "$(curl -sSfL https://release.solana.com/v1.18.0/install)"

# Add to PATH
export PATH="$HOME/.local/share/solana/install/active_release/bin:$PATH"
```

### Validator Setup

```bash
# Create identity
solana-keygen new -o ~/validator-keypair.json

# Create vote account
solana-keygen new -o ~/vote-account-keypair.json

# Configure
solana config set --url https://api.mainnet-beta.solana.com

# Start validator
solana-validator \
  --identity ~/validator-keypair.json \
  --vote-account ~/vote-account-keypair.json \
  --rpc-port 8899 \
  --dynamic-port-range 8000-8020 \
  --entrypoint entrypoint.mainnet-beta.solana.com:8001 \
  --expected-genesis-hash <HASH> \
  --limit-ledger-size \
  --log ~/solana-validator.log
```

### RPC Node

```bash
# Start RPC-only node (no voting)
solana-validator \
  --identity ~/validator-keypair.json \
  --no-voting \
  --rpc-port 8899 \
  --private-rpc \
  --full-rpc-api \
  --enable-rpc-transaction-history
```

---

## Monitoring

### Prometheus + Grafana

```yaml
# docker-compose.yml
version: '3'
services:
  prometheus:
    image: prom/prometheus
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
    ports:
      - "9090:9090"

  grafana:
    image: grafana/grafana
    ports:
      - "3000:3000"
    volumes:
      - grafana-data:/var/lib/grafana

volumes:
  grafana-data:
```

```yaml
# prometheus.yml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'geth'
    static_configs:
      - targets: ['localhost:6060']

  - job_name: 'lighthouse'
    static_configs:
      - targets: ['localhost:5054']
```

### Key Metrics

| Metric | What to Monitor |
|--------|-----------------|
| Sync status | Blocks behind tip |
| Peer count | Connection health |
| Memory usage | Resource limits |
| Disk I/O | Storage performance |
| RPC latency | Request performance |
| Error rate | Node health |

### Alerts

```yaml
# alertmanager rules
groups:
  - name: node_alerts
    rules:
      - alert: NodeDown
        expr: up == 0
        for: 5m

      - alert: NodeOutOfSync
        expr: eth_syncing > 100
        for: 10m

      - alert: LowPeerCount
        expr: net_peers < 5
        for: 5m
```

---

## Infrastructure

### Hardware Requirements

| Chain | Type | CPU | RAM | Storage |
|-------|------|-----|-----|---------|
| Bitcoin | Full | 4+ cores | 8GB | 600GB SSD |
| Bitcoin | Archive | 4+ cores | 16GB | 600GB+ SSD |
| Ethereum | Full | 8+ cores | 32GB | 2TB NVMe |
| Ethereum | Archive | 8+ cores | 64GB | 14TB+ NVMe |
| Solana | RPC | 16+ cores | 256GB | 2TB NVMe |
| Solana | Validator | 16+ cores | 512GB | 2TB+ NVMe |

### Cloud Providers

| Provider | Product | Use Case |
|----------|---------|----------|
| AWS | i3.xlarge+ | General |
| GCP | n2-standard-16 | General |
| Hetzner | AX-series | Cost-effective |
| Latitude.sh | Bare metal | High performance |

### Network

- Open required ports (P2P, RPC)
- Use firewall to restrict RPC access
- Consider private VPC for validators
- DDoS protection for public RPC

---

## Backup & Recovery

### Bitcoin

```bash
# Backup wallet
bitcoin-cli backupwallet /path/to/backup.dat

# Backup blocks (optional)
cp -r ~/.bitcoin/blocks /backup/
```

### Ethereum

```bash
# Export keystore
cp -r ~/.ethereum/keystore /backup/

# Snapshot (Geth)
geth snapshot prune-block --datadir /data/geth
```

### Solana

```bash
# Backup validator identity
cp ~/validator-keypair.json /backup/

# Backup vote account
cp ~/vote-account-keypair.json /backup/

# Ledger snapshot
solana-ledger-tool create-snapshot <SLOT> /backup/
```

---

## Troubleshooting

### Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| Slow sync | Low resources | Increase cache, NVMe |
| No peers | Firewall | Open P2P ports |
| RPC timeout | Overloaded | Scale or rate limit |
| Disk full | Blockchain growth | Prune or expand |
| OOM killed | Insufficient RAM | Increase memory |

### Debug Commands

```bash
# Bitcoin
bitcoin-cli getpeerinfo
bitcoin-cli getblockchaininfo

# Geth
geth attach --exec "admin.peers.length"
geth attach --exec "eth.syncing"

# Solana
solana catchup ~/validator-keypair.json
solana gossip
```
