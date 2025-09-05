# StellarForge - Cosmic Trading Station

A decentralized interstellar exchange for asteroid mining and resource trading built on the Stacks blockchain. StellarForge enables miners to discover nebulae, mine asteroids, and trade cosmic resources through an automated market maker (AMM) system.

## 🌌 Overview

StellarForge is a space-themed DeFi protocol that gamifies trading through cosmic metaphors. Users can:

- **Discover Nebulae**: Create new trading pairs between cosmic elements
- **Mine Asteroids**: Provide liquidity to earn bond crystals
- **Execute Fusion Trading**: Swap resources through an AMM mechanism
- **Extract Resources**: Remove liquidity to claim underlying assets

## 🚀 Key Features

### Automated Market Making
- Constant product formula for resource swaps
- Dynamic pricing based on nebula reserves
- Slippage protection through minimum output requirements

### Liquidity Mining
- Bond crystal rewards for liquidity providers
- Proportional share tracking in stellar nebulae
- Fair initial bond distribution based on minimum reserves

### Station Management
- Commander-controlled emergency lockdown system
- Configurable cosmic tax (trading fees)
- Element approval/ban system for security

### Advanced Trading
- Exact input and exact output swap modes
- Simulation functions for trade preview
- Tax collection and fee distribution

## 📋 Contract Constants

```clarity
station-commander: tx-sender  // Contract deployer has admin privileges
cosmic-tax: 35               // Default 0.35% trading fee
```

### Error Codes
- `u300`: Commander-only function
- `u301`: Access denied
- `u302`: Invalid cargo amount
- `u303`: Empty hold (insufficient bonds)
- `u304`: Nebula missing
- `u305`: Banned element
- `u306`: Wormhole collapse (slippage exceeded)
- `u307`: Nebula already exists
- `u308`: Asteroid depleted
- `u309`: Excessive taxation (>12%)
- `u310`: Solar storm (lockdown active)

## 🎮 Core Functions

### Station Command (Admin Only)

#### `initiate-lockdown(lockdown: bool)`
Activates or deactivates emergency station lockdown, preventing all trading operations.

```clarity
(contract-call? .stellar-forge initiate-lockdown true)
```

#### `adjust-cosmic-tax(new-tax: uint)`
Updates trading fee (max 12% = 1200 basis points).

```clarity
(contract-call? .stellar-forge adjust-cosmic-tax u50) ;; 0.5%
```

#### `approve-element(element: principal)` / `ban-element(element: principal)`
Controls which elements can be traded on the platform.

### Nebula Management

#### `discover-nebula(element-x: principal, element-y: principal, mass-x: uint, mass-y: uint)`
Creates a new trading pair with initial liquidity. Returns initial bond crystals awarded to discoverer.

**Parameters:**
- `element-x/element-y`: The two elements to pair
- `mass-x/mass-y`: Initial reserves for each element

**Example:**
```clarity
(contract-call? .stellar-forge discover-nebula 
  'SP1234...GOLD 'SP5678...SILVER 
  u1000000 u2000000)
```

#### `mine-asteroid(element-x: principal, element-y: principal, mass-x: uint, mass-y: uint, min-bonds: uint)`
Adds liquidity to existing nebula and receives bond crystals proportional to contribution.

**Bond Calculation:**
- Bonds from X = (mass-x × existing-bonds) ÷ existing-mass-x
- Bonds from Y = (mass-y × existing-bonds) ÷ existing-mass-y
- New bonds = minimum of the two calculations

#### `extract-resources(element-x: principal, element-y: principal, bonds-to-burn: uint, min-mass-x: uint, min-mass-y: uint)`
Burns bond crystals to withdraw proportional share of underlying reserves.

**Extraction Formula:**
- Mass X = (bonds-to-burn × total-mass-x) ÷ total-bonds
- Mass Y = (bonds-to-burn × total-mass-y) ÷ total-bonds

### Fusion Trading (Swapping)

#### `execute-fusion-exact(element-in: principal, element-out: principal, cargo-in: uint, min-cargo-out: uint)`
Swaps exact input amount for variable output (similar to Uniswap's exactInputSingle).

**Pricing Formula:**
```
tax-adjusted-input = input × (1 - tax-rate)
output = (tax-adjusted-input × reserve-out) ÷ (reserve-in + tax-adjusted-input)
```

#### `reverse-fusion-exact(element-in: principal, element-out: principal, cargo-out: uint, max-cargo-in: uint)`
Swaps variable input for exact output amount.

**Reverse Calculation:**
```
input-needed = (output × reserve-in) ÷ (reserve-out - output) + 1
```

### Read-Only Functions

#### `scan-nebula(element-x: principal, element-y: principal)`
Returns complete nebula data including reserves, bonds, and tax collected.

#### `check-miner-bonds(miner: principal, element-x: principal, element-y: principal)`
Gets bond crystal balance for specific miner in specific nebula.

#### `simulate-fusion(element-in: principal, element-out: principal, cargo-in: uint)`
Previews swap output without executing transaction.

#### `station-status()`
Returns current station configuration and statistics.

#### `nebula-exists(element-x: principal, element-y: principal)`
Checks if trading pair exists.

#### `is-element-approved(element: principal)`
Verifies element approval status.

## 🔧 Technical Details

### Element Ordering
The contract automatically orders element pairs to ensure consistent storage keys:
- Elements are sorted by their consensus buffer representation
- This prevents duplicate pairs (A,B) and (B,A)

### Precision and Rounding
- All calculations use integer arithmetic
- Division rounds down (floor division)
- Small precision losses may occur in complex multi-hop operations

### Security Features
- Emergency lockdown capability
- Maximum tax rate enforcement (12%)
- Slippage protection on all trades
- Input validation on all parameters

## 📊 Data Structures

### Stellar Nebulae Map
```clarity
{
  mass-x: uint,           // Reserve of element X
  mass-y: uint,           // Reserve of element Y  
  stellar-bonds: uint,    // Total bond crystals issued
  tax-collected-x: uint,  // Accumulated fees in element X
  tax-collected-y: uint,  // Accumulated fees in element Y
  discovered-at: uint     // Block height of discovery
}
```

### Miner Bonds Map
```clarity
{
  bond-crystals: uint     // Miner's share of the nebula
}
```

## 🎯 Usage Examples

### Creating a New Trading Pair
```clarity
;; Discover Gold-Silver nebula with initial liquidity
(contract-call? .stellar-forge discover-nebula 
  'SP1234...GOLD 'SP5678...SILVER 
  u1000000 u2000000)
```

### Adding Liquidity
```clarity
;; Add 500k GOLD and 1M SILVER, expect at least 100 bonds
(contract-call? .stellar-forge mine-asteroid
  'SP1234...GOLD 'SP5678...SILVER
  u500000 u1000000 u100)
```

### Trading Resources
```clarity
;; Swap 10k GOLD for SILVER, minimum 19k SILVER expected
(contract-call? .stellar-forge execute-fusion-exact
  'SP1234...GOLD 'SP5678...SILVER
  u10000 u19000)
```

### Removing Liquidity  
```clarity
;; Burn 50 bonds to extract proportional GOLD and SILVER
(contract-call? .stellar-forge extract-resources
  'SP1234...GOLD 'SP5678...SILVER
  u50 u40000 u80000)
```

## ⚠️ Important Considerations

### Impermanent Loss
Liquidity providers face impermanent loss if relative prices change significantly between deposit and withdrawal.

### Front-Running
Large trades may be subject to MEV attacks. Consider using private mempools or commit-reveal schemes for sensitive operations.

### Tax Implications
Trading fees are collected but not automatically distributed. The station commander controls fee collection and distribution.

### Emergency Scenarios
The station commander can activate lockdown mode, freezing all trading operations indefinitely.

## 🛡️ Security Auditing

Before mainnet deployment, ensure:
- [ ] Comprehensive unit test coverage
- [ ] Integration testing with various element tokens
- [ ] Professional smart contract audit
- [ ] Economic modeling and game theory analysis
- [ ] Gas optimization review