# Smart Contract Security

Security audit checklist for blockchain development.

## Universal Vulnerabilities

### 1. Access Control

```
RISK: Unauthorized access to privileged functions
```

**Check:**
- [ ] All admin functions have proper access control
- [ ] Role-based permissions correctly implemented
- [ ] Owner/admin cannot be zero address
- [ ] Ownership transfer is two-step

**Solidity:**
```solidity
// BAD
function withdraw() external {
    payable(msg.sender).transfer(address(this).balance);
}

// GOOD
function withdraw() external onlyOwner {
    payable(msg.sender).transfer(address(this).balance);
}
```

**Anchor:**
```rust
// BAD
pub fn withdraw(ctx: Context<Withdraw>) -> Result<()> {
    // No authority check
}

// GOOD
#[account(constraint = authority.key() == vault.authority @ ErrorCode::Unauthorized)]
pub authority: Signer<'info>,
```

---

### 2. Reentrancy

```
RISK: Recursive calls drain funds
```

**Check:**
- [ ] State changes before external calls (CEI pattern)
- [ ] ReentrancyGuard on vulnerable functions
- [ ] No callbacks to untrusted contracts

**Solidity:**
```solidity
// BAD
function withdraw(uint256 amount) external {
    (bool success,) = msg.sender.call{value: amount}("");
    balances[msg.sender] -= amount; // State change AFTER call
}

// GOOD
function withdraw(uint256 amount) external nonReentrant {
    balances[msg.sender] -= amount; // State change BEFORE call
    (bool success,) = msg.sender.call{value: amount}("");
    require(success);
}
```

---

### 3. Integer Overflow/Underflow

```
RISK: Unexpected behavior due to arithmetic wrap-around
```

**Solidity 0.8+:** Built-in overflow checks
**Solidity <0.8:** Use SafeMath

**Rust/Anchor:**
```rust
// BAD
let new_amount = amount + deposit; // Can overflow in release

// GOOD
let new_amount = amount.checked_add(deposit).ok_or(ErrorCode::Overflow)?;
```

---

### 4. Oracle Manipulation

```
RISK: Price oracle returns manipulated data
```

**Check:**
- [ ] Use TWAP (Time-Weighted Average Price)
- [ ] Multiple oracle sources
- [ ] Sanity checks on price data
- [ ] Fallback mechanisms

```solidity
// BAD: Single block spot price
uint256 price = pair.getReserves()[0] / pair.getReserves()[1];

// GOOD: TWAP from Chainlink
(, int256 price,,,) = priceFeed.latestRoundData();
require(price > 0, "Invalid price");
require(block.timestamp - updatedAt < MAX_DELAY, "Stale price");
```

---

### 5. Flash Loan Attacks

```
RISK: Instant large capital manipulation
```

**Check:**
- [ ] Governance has timelock
- [ ] Price oracles are manipulation-resistant
- [ ] Critical operations span multiple blocks
- [ ] Snapshot balances for voting

---

## Solana-Specific

### Account Validation

```
RISK: Type confusion, wrong account passed
```

```rust
// BAD: Only checks if account is signer
pub authority: Signer<'info>,

// GOOD: Validates account type and ownership
#[account(
    mut,
    has_one = authority,
    constraint = vault.is_initialized @ ErrorCode::NotInitialized
)]
pub vault: Account<'info, Vault>,
```

### PDA Security

```
RISK: Incorrect PDA derivation allows unauthorized access
```

```rust
// GOOD: Store and validate bump
#[account]
pub struct Vault {
    pub authority: Pubkey,
    pub bump: u8, // Store bump seed
}

// Validate PDA
#[account(
    seeds = [b"vault", authority.key().as_ref()],
    bump = vault.bump // Use stored bump
)]
pub vault: Account<'info, Vault>,
```

### CPI Security

```
RISK: Arbitrary CPI to malicious programs
```

```rust
// GOOD: Validate program ID
#[account(constraint = token_program.key() == token::ID)]
pub token_program: Program<'info, Token>,
```

---

## EVM-Specific

### Delegate Call

```
RISK: Storage collision in proxy patterns
```

```solidity
// Check storage layout compatibility
// Use OpenZeppelin upgradeable contracts
// Never delegatecall to untrusted contracts
```

### tx.origin

```
RISK: Phishing attacks
```

```solidity
// BAD
require(tx.origin == owner);

// GOOD
require(msg.sender == owner);
```

### Frontrunning

```
RISK: MEV extraction, sandwich attacks
```

**Mitigations:**
- Commit-reveal schemes
- Flashbots/MEV protection
- Slippage limits
- Deadline parameters

```solidity
function swap(
    uint256 amountIn,
    uint256 amountOutMin, // Slippage protection
    uint256 deadline      // Deadline protection
) external {
    require(block.timestamp <= deadline, "Expired");
    // ...
    require(amountOut >= amountOutMin, "Slippage");
}
```

---

## Bitcoin-Specific

### UTXO Management

```
RISK: Accidental inscription destruction
```

- Track satoshi ordinal positions
- Never split inscription UTXOs incorrectly
- Verify inscription location before spending

### Fee Sniping

```
RISK: Transactions stuck or replaced
```

- Use appropriate fee rates
- Consider RBF for time-sensitive txs
- Monitor mempool for replacements

---

## Audit Process

### Pre-Audit

1. [ ] Code freeze
2. [ ] Full test coverage
3. [ ] Documentation complete
4. [ ] Known issues documented

### During Audit

1. [ ] Line-by-line review
2. [ ] Automated tools (Slither, Mythril, Soteria)
3. [ ] Economic model analysis
4. [ ] Attack vector brainstorming

### Post-Audit

1. [ ] Fix all critical/high issues
2. [ ] Re-review fixes
3. [ ] Final report
4. [ ] Bug bounty program

## Tools

| Chain | Tool | Purpose |
|-------|------|---------|
| EVM | Slither | Static analysis |
| EVM | Mythril | Symbolic execution |
| EVM | Echidna | Fuzzing |
| EVM | Foundry invariant tests | Property testing |
| Solana | Soteria | Static analysis |
| Solana | Trdelnik | Fuzzing |
| All | Manual review | Logic errors |

## Severity Classification

| Level | Impact | Examples |
|-------|--------|----------|
| Critical | Direct fund loss | Reentrancy, access control bypass |
| High | Significant loss/DoS | Price manipulation, privilege escalation |
| Medium | Limited impact | Unexpected behavior, minor fund risk |
| Low | Minimal impact | Gas inefficiency, code quality |
| Informational | Best practices | Naming, documentation |
