# Solana Development

Solana/Anchor development guidelines.

## Tech Stack

| Component | Tool |
|-----------|------|
| Language | Rust |
| Framework | Anchor |
| Client | @solana/web3.js, @coral-xyz/anchor |
| Testing | Bankrun / anchor test |
| Wallet | Phantom, Backpack |

## Project Structure

```
project/
├── programs/
│   └── my_program/
│       ├── Cargo.toml
│       └── src/
│           ├── lib.rs           # Entry point
│           ├── state.rs         # Account structs
│           ├── instructions/    # Instruction handlers
│           └── errors.rs        # Custom errors
├── tests/
│   └── my_program.ts
├── app/                         # Frontend (optional)
├── Anchor.toml
└── Cargo.toml
```

## Anchor Basics

### Program Structure

```rust
use anchor_lang::prelude::*;

declare_id!("YOUR_PROGRAM_ID");

#[program]
pub mod my_program {
    use super::*;

    pub fn initialize(ctx: Context<Initialize>, data: u64) -> Result<()> {
        let account = &mut ctx.accounts.my_account;
        account.data = data;
        account.authority = ctx.accounts.authority.key();
        Ok(())
    }
}

#[derive(Accounts)]
pub struct Initialize<'info> {
    #[account(
        init,
        payer = authority,
        space = 8 + MyAccount::INIT_SPACE
    )]
    pub my_account: Account<'info, MyAccount>,

    #[account(mut)]
    pub authority: Signer<'info>,

    pub system_program: Program<'info, System>,
}

#[account]
#[derive(InitSpace)]
pub struct MyAccount {
    pub authority: Pubkey,
    pub data: u64,
}
```

### Account Constraints

```rust
// Common constraints
#[account(mut)]                              // Mutable
#[account(signer)]                           // Must sign
#[account(init, payer = x, space = N)]       // Create new
#[account(seeds = [b"seed"], bump)]          // PDA
#[account(has_one = authority)]              // Ownership check
#[account(constraint = condition @ Error)]   // Custom check
#[account(close = destination)]              // Close account
```

### PDA (Program Derived Address)

```rust
// Derive PDA
#[account(
    seeds = [b"vault", user.key().as_ref()],
    bump
)]
pub vault: Account<'info, Vault>,

// In instruction
let seeds = &[
    b"vault",
    user.key().as_ref(),
    &[ctx.bumps.vault],
];
let signer = &[&seeds[..]];

// CPI with PDA signer
token::transfer(
    CpiContext::new_with_signer(
        ctx.accounts.token_program.to_account_info(),
        Transfer { ... },
        signer,
    ),
    amount,
)?;
```

## Common Patterns

### SPL Token Operations

```rust
use anchor_spl::token::{self, Token, TokenAccount, Mint, Transfer};

// Transfer tokens
token::transfer(
    CpiContext::new(
        ctx.accounts.token_program.to_account_info(),
        Transfer {
            from: ctx.accounts.from.to_account_info(),
            to: ctx.accounts.to.to_account_info(),
            authority: ctx.accounts.authority.to_account_info(),
        },
    ),
    amount,
)?;
```

### Associated Token Account

```rust
use anchor_spl::associated_token::AssociatedToken;

#[derive(Accounts)]
pub struct CreateATA<'info> {
    #[account(
        init_if_needed,
        payer = payer,
        associated_token::mint = mint,
        associated_token::authority = owner,
    )]
    pub ata: Account<'info, TokenAccount>,
    pub mint: Account<'info, Mint>,
    pub owner: SystemAccount<'info>,
    #[account(mut)]
    pub payer: Signer<'info>,
    pub token_program: Program<'info, Token>,
    pub associated_token_program: Program<'info, AssociatedToken>,
    pub system_program: Program<'info, System>,
}
```

### Error Handling

```rust
#[error_code]
pub enum ErrorCode {
    #[msg("Unauthorized access")]
    Unauthorized,

    #[msg("Insufficient funds")]
    InsufficientFunds,

    #[msg("Invalid amount")]
    InvalidAmount,
}

// Usage
require!(amount > 0, ErrorCode::InvalidAmount);
require_keys_eq!(ctx.accounts.authority.key(), account.authority, ErrorCode::Unauthorized);
```

## Testing

```typescript
import * as anchor from "@coral-xyz/anchor";
import { Program } from "@coral-xyz/anchor";
import { MyProgram } from "../target/types/my_program";

describe("my_program", () => {
  const provider = anchor.AnchorProvider.env();
  anchor.setProvider(provider);

  const program = anchor.workspace.MyProgram as Program<MyProgram>;

  it("initializes", async () => {
    const myAccount = anchor.web3.Keypair.generate();

    await program.methods
      .initialize(new anchor.BN(100))
      .accounts({
        myAccount: myAccount.publicKey,
        authority: provider.wallet.publicKey,
        systemProgram: anchor.web3.SystemProgram.programId,
      })
      .signers([myAccount])
      .rpc();

    const account = await program.account.myAccount.fetch(myAccount.publicKey);
    assert.equal(account.data.toNumber(), 100);
  });
});
```

## Security Checklist

- [ ] Owner/authority checks on all state-modifying instructions
- [ ] Signer validation
- [ ] Account type validation (prevent type confusion)
- [ ] PDA bump seed stored and validated
- [ ] Integer overflow checks (checked_add, checked_sub)
- [ ] Reentrancy considerations for CPI
- [ ] Close account dust attacks prevention

## Commands

```bash
# Build
anchor build

# Test
anchor test

# Test with logs
anchor test -- --features debug

# Deploy to devnet
anchor deploy --provider.cluster devnet

# Verify on explorer
anchor verify <program-id>

# Generate IDL
anchor idl init <program-id> --filepath target/idl/xxx.json
```

## Gas Optimization

| Technique | Savings |
|-----------|---------|
| Use `AccountInfo` instead of `Account` when not deserializing | ~5000 CU |
| Batch instructions in single tx | Amortize base cost |
| Use zero-copy for large accounts | Significant for >1KB |
| Minimize account size | 0.00000348 SOL per byte per epoch |
