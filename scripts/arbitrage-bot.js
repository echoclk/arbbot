const { ethers } = require('ethers');

/**
 * Arbitrage bot that monitors price differences and executes trades
 */
class ArbitrageBot {
  constructor(contractAddress, provider, wallet) {
    this.contractAddress = contractAddress;
    this.provider = provider;
    this.wallet = wallet;
    this.contract = null; // Would be initialized with contract ABI
    
    this.minProfitThreshold = ethers.utils.parseEther("0.01"); // Minimum 0.01 ETH profit
    this.maxSlippage = 300; // 3% max slippage
  }

  /**
   * Monitor for arbitrage opportunities
   */
  async startMonitoring() {
    console.log("Starting arbitrage monitoring...");
    
    // Common token pairs to monitor
    const tokenPairs = [
      {
        name: "WETH/USDC",
        tokenA: "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2", // WETH
        tokenB: "0xA0b86a33E6417Fad2A5B6bDa5Dd2cD5d9a4C1f8", // USDC
        amount: ethers.utils.parseEther("1") // 1 WETH
      },
      {
        name: "WETH/DAI", 
        tokenA: "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2", // WETH
        tokenB: "0x6B175474E89094C44Da98b954EedeAC495271d0F", // DAI
        amount: ethers.utils.parseEther("1") // 1 WETH
      }
    ];

    setInterval(async () => {
      try {
        for (const pair of tokenPairs) {
          await this.checkArbitrageOpportunity(pair);
        }
      } catch (error) {
        console.error("Error monitoring opportunities:", error);
      }
    }, 10000); // Check every 10 seconds
  }

  /**
   * Check for arbitrage opportunity for a token pair
   */
  async checkArbitrageOpportunity(pair) {
    try {
      // This would call the contract's getArbitrageOpportunity function
      const opportunity = await this.contract.getArbitrageOpportunity(
        pair.tokenA,
        pair.tokenB,
        pair.amount
      );

      const [uniswapProfit, sushiProfit, isUniswapFirst] = opportunity;
      const maxProfit = uniswapProfit.gt(sushiProfit) ? uniswapProfit : sushiProfit;

      if (maxProfit.gt(this.minProfitThreshold)) {
        console.log(`🚀 Arbitrage opportunity found for ${pair.name}:`);
        console.log(`- Max profit: ${ethers.utils.formatEther(maxProfit)} ETH`);
        console.log(`- Direction: ${isUniswapFirst ? 'Uniswap → SushiSwap' : 'SushiSwap → Uniswap'}`);
        
        await this.executeArbitrage(pair, maxProfit, isUniswapFirst);
      }
    } catch (error) {
      console.error(`Error checking ${pair.name}:`, error);
    }
  }

  /**
   * Execute arbitrage trade
   */
  async executeArbitrage(pair, expectedProfit, uniswapFirst) {
    try {
      console.log(`Executing arbitrage for ${pair.name}...`);
      
      // Calculate minimum amounts with slippage protection
      const minAmountUniswap = expectedProfit.mul(10000 - this.maxSlippage).div(10000);
      const minAmountSushiswap = expectedProfit.mul(10000 - this.maxSlippage).div(10000);

      const params = {
        tokenA: pair.tokenA,
        tokenB: pair.tokenB,
        amountIn: pair.amount,
        amountOutMinUniswap: minAmountUniswap,
        amountOutMinSushiswap: minAmountSushiswap,
        uniswapFirst: uniswapFirst
      };

      // Execute the arbitrage
      const tx = await this.contract.executeArbitrage(params, {
        gasLimit: 500000,
        gasPrice: await this.provider.getGasPrice()
      });

      console.log(`Transaction sent: ${tx.hash}`);
      const receipt = await tx.wait();
      console.log(`✅ Arbitrage executed successfully in block ${receipt.blockNumber}`);
      
    } catch (error) {
      console.error("Failed to execute arbitrage:", error);
    }
  }

  /**
   * Calculate gas costs and profitability
   */
  async calculateProfitability(expectedProfit) {
    const gasPrice = await this.provider.getGasPrice();
    const estimatedGas = ethers.BigNumber.from("400000"); // Estimated gas for arbitrage
    const gasCost = gasPrice.mul(estimatedGas);
    
    return expectedProfit.sub(gasCost);
  }
}

module.exports = ArbitrageBot;