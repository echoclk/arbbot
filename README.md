# DeFi Flash Arbitrage Contract

A sophisticated Solidity smart contract that executes arbitrage opportunities between Uniswap and SushiSwap using Aave flash loans for maximum capital efficiency.

## 🚀 Features

- **Flash Loan Integration**: Uses Aave V2 flash loans to borrow capital without collateral
- **Cross-DEX Arbitrage**: Exploits price differences between Uniswap and SushiSwap
- **Gas Optimized**: Efficient contract design to minimize transaction costs
- **Automated Monitoring**: JavaScript bot to detect and execute profitable opportunities
- **Safety Features**: Built-in slippage protection and emergency withdrawal functions
- **Modular Design**: Clean, well-documented Solidity code following best practices

## 📋 Prerequisites

- Node.js v16 or higher
- Solidity compiler (solc) v0.8.19
- Ethereum wallet with ETH for gas fees
- Access to Ethereum mainnet RPC endpoint (Infura, Alchemy, etc.)

## 🏗️ Architecture

### Core Contract: `FlashArbitrage.sol`

The main contract implements the flash loan receiver interface and orchestrates the arbitrage logic:

1. **Flash Loan Request**: Borrows tokens from Aave without collateral
2. **DEX Trading**: Executes trades on Uniswap and SushiSwap
3. **Profit Calculation**: Ensures profitability after loan repayment
4. **Loan Repayment**: Returns borrowed amount plus premium to Aave

### Key Functions

- `executeArbitrage()`: Initiates flash loan and arbitrage sequence
- `getArbitrageOpportunity()`: Calculates potential profits for token pairs
- `executeOperation()`: Flash loan callback that performs the arbitrage
- `emergencyWithdraw()`: Safety function for contract owner

## 📊 How It Works

```mermaid
graph TD
    A[Detect Price Difference] --> B[Request Flash Loan from Aave]
    B --> C[Receive Borrowed Tokens]
    C --> D{Which DEX is Cheaper?}
    D -->|Uniswap| E[Buy on Uniswap]
    D -->|SushiSwap| F[Buy on SushiSwap]
    E --> G[Sell on SushiSwap]
    F --> H[Sell on Uniswap]
    G --> I[Repay Flash Loan + Fee]
    H --> I
    I --> J[Keep Remaining Profit]
```

## 🔧 Deployment

1. **Set up environment variables**:
   ```bash
   cp .env.example .env
   # Edit .env with your configuration
   ```

2. **Compile contracts** (in production environment):
   ```bash
   solc --optimize --abi --bin contracts/FlashArbitrage.sol -o build/
   ```

3. **Deploy contract**:
   ```bash
   npm run deploy
   ```

## 🤖 Running the Arbitrage Bot

The included JavaScript bot monitors for arbitrage opportunities and automatically executes profitable trades:

```bash
npm run start-bot
```

The bot will:
- Monitor WETH/USDC and WETH/DAI pairs every 10 seconds
- Execute trades when profit exceeds the minimum threshold
- Account for gas costs and slippage protection

## ⚠️ Risk Considerations

- **Slippage Risk**: Large trades may experience significant price impact
- **Gas Costs**: High network congestion can make arbitrage unprofitable
- **MEV Competition**: Other bots may front-run your transactions
- **Smart Contract Risk**: Potential bugs or vulnerabilities in the code
- **Flash Loan Fees**: Aave charges 0.09% premium on flash loans

## 🔒 Security Features

- **Owner-only Functions**: Critical functions restricted to contract owner
- **Reentrancy Protection**: SafeERC20 library prevents reentrancy attacks
- **Emergency Withdrawal**: Ability to recover funds in case of emergency
- **Input Validation**: Comprehensive checks on function parameters

## 📈 Profitability Analysis

Minimum profit calculation:
```
Required Profit = Flash Loan Fee + Gas Costs + Desired Margin
Flash Loan Fee = Borrowed Amount × 0.09%
Gas Costs = Gas Price × Gas Limit (≈400,000)
```

## 🧪 Testing Strategy

Before mainnet deployment:

1. **Fork Testing**: Test on mainnet fork using tools like Hardhat
2. **Testnet Deployment**: Deploy on Goerli/Sepolia for integration testing  
3. **Small Amount Testing**: Start with minimal amounts on mainnet
4. **Monitoring**: Implement comprehensive logging and monitoring

## 📚 Additional Resources

- [Aave Flash Loans Documentation](https://docs.aave.com/developers/guides/flash-loans)
- [Uniswap V2 Documentation](https://docs.uniswap.org/protocol/V2/introduction)
- [SushiSwap Documentation](https://dev.sushi.com/)

## ⚖️ License

MIT License - see LICENSE file for details

## ⚠️ Disclaimer

This code is for educational purposes. DeFi protocols carry significant financial risks. Always conduct thorough testing and audits before deploying to mainnet with significant capital.