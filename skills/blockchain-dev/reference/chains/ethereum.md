# Ethereum/EVM Development

Solidity and EVM-compatible chain development guidelines.

## Tech Stack

| Component | Tool |
|-----------|------|
| Language | Solidity |
| Framework | Foundry (preferred) / Hardhat |
| Testing | Forge / Hardhat |
| Client | ethers.js v6 / viem |
| Wallet | MetaMask, Rainbow |

## Project Structure (Foundry)

```
project/
├── src/
│   ├── Token.sol
│   └── interfaces/
├── test/
│   ├── Token.t.sol
│   └── mocks/
├── script/
│   └── Deploy.s.sol
├── lib/                    # Dependencies (git submodules)
├── foundry.toml
└── remappings.txt
```

## Solidity Basics

### Contract Structure

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract MyToken is ERC20, Ownable {
    uint256 public constant MAX_SUPPLY = 1_000_000 * 1e18;

    error ExceedsMaxSupply();

    event Minted(address indexed to, uint256 amount);

    constructor() ERC20("MyToken", "MTK") Ownable(msg.sender) {}

    function mint(address to, uint256 amount) external onlyOwner {
        if (totalSupply() + amount > MAX_SUPPLY) revert ExceedsMaxSupply();
        _mint(to, amount);
        emit Minted(to, amount);
    }
}
```

### Common Patterns

#### Access Control

```solidity
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

contract MyContract is AccessControl {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
    }

    function adminOnly() external onlyRole(ADMIN_ROLE) {
        // ...
    }
}
```

#### Upgradeable Contract (UUPS)

```solidity
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract MyContract is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    uint256 public value;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(uint256 _value) external initializer {
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();
        value = _value;
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}
}
```

#### Reentrancy Guard

```solidity
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract Vault is ReentrancyGuard {
    mapping(address => uint256) public balances;

    function withdraw(uint256 amount) external nonReentrant {
        require(balances[msg.sender] >= amount, "Insufficient balance");
        balances[msg.sender] -= amount;
        (bool success,) = msg.sender.call{value: amount}("");
        require(success, "Transfer failed");
    }
}
```

## Testing (Foundry)

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {MyToken} from "../src/MyToken.sol";

contract MyTokenTest is Test {
    MyToken public token;
    address public owner;
    address public user;

    function setUp() public {
        owner = makeAddr("owner");
        user = makeAddr("user");

        vm.prank(owner);
        token = new MyToken();
    }

    function test_Mint() public {
        vm.prank(owner);
        token.mint(user, 1000e18);

        assertEq(token.balanceOf(user), 1000e18);
    }

    function test_RevertWhen_NotOwner() public {
        vm.prank(user);
        vm.expectRevert();
        token.mint(user, 1000e18);
    }

    function testFuzz_Mint(uint256 amount) public {
        amount = bound(amount, 0, token.MAX_SUPPLY());

        vm.prank(owner);
        token.mint(user, amount);

        assertEq(token.balanceOf(user), amount);
    }
}
```

### Fork Testing

```solidity
contract ForkTest is Test {
    uint256 mainnetFork;

    function setUp() public {
        mainnetFork = vm.createFork(vm.envString("ETH_RPC_URL"));
        vm.selectFork(mainnetFork);
    }

    function test_ForkState() public {
        // Test against mainnet state
    }
}
```

## Deployment Script

```solidity
// script/Deploy.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {MyToken} from "../src/MyToken.sol";

contract DeployScript is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);

        MyToken token = new MyToken();
        console.log("Token deployed at:", address(token));

        vm.stopBroadcast();
    }
}
```

## Security Checklist

- [ ] Reentrancy protection (CEI pattern or ReentrancyGuard)
- [ ] Integer overflow (Solidity 0.8+ has built-in checks)
- [ ] Access control on all sensitive functions
- [ ] Input validation
- [ ] Avoid tx.origin for authentication
- [ ] Check return values of external calls
- [ ] Avoid unbounded loops
- [ ] Proper visibility (external vs public)
- [ ] Immutable/constant where possible
- [ ] Events for all state changes
- [ ] Upgrade safety (storage layout)

## Gas Optimization

| Technique | Gas Saved |
|-----------|-----------|
| Use `calldata` instead of `memory` for read-only params | ~60 per word |
| Use `uint256` instead of smaller uints | Avoid conversion |
| Pack storage variables | 20000 per slot |
| Use `unchecked` for safe math | ~100 per operation |
| Cache storage variables in memory | 100 per SLOAD |
| Use `++i` instead of `i++` | ~5 |
| Use custom errors instead of require strings | Significant |

```solidity
// Good: Custom error + unchecked
error InsufficientBalance();

function withdraw(uint256 amount) external {
    uint256 balance = balances[msg.sender];
    if (balance < amount) revert InsufficientBalance();
    unchecked {
        balances[msg.sender] = balance - amount;
    }
    // ...
}
```

## Commands

```bash
# Build
forge build

# Test
forge test

# Test with verbosity
forge test -vvvv

# Gas report
forge test --gas-report

# Coverage
forge coverage

# Deploy
forge script script/Deploy.s.sol --rpc-url $RPC_URL --broadcast --verify

# Verify
forge verify-contract <address> src/MyToken.sol:MyToken --chain mainnet

# Format
forge fmt
```

## Networks

| Network | Chain ID | RPC |
|---------|----------|-----|
| Ethereum | 1 | Alchemy/Infura |
| Sepolia | 11155111 | Alchemy/Infura |
| Base | 8453 | base-mainnet.g.alchemy.com |
| Arbitrum | 42161 | arb1.arbitrum.io/rpc |
| Polygon | 137 | polygon-rpc.com |
