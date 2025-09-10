// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IFlashLoanReceiver.sol";
import "./interfaces/ILendingPoolAddressesProvider.sol";
import "./interfaces/ILendingPool.sol";
import "./interfaces/IUniswapV2Router.sol";
import "./interfaces/IERC20.sol";
import "./libraries/SafeMath.sol";
import "./libraries/SafeERC20.sol";

/**
 * @title FlashArbitrage
 * @dev Executes arbitrage opportunities between Uniswap and SushiSwap using Aave flash loans
 * @author DeFi Arbitrage Bot
 */
contract FlashArbitrage is IFlashLoanReceiver {
    using SafeMath for uint256;
    using SafeERC20 for IERC20;

    ILendingPoolAddressesProvider public immutable ADDRESSES_PROVIDER;
    ILendingPool public immutable LENDING_POOL;
    
    IUniswapV2Router02 public constant UNISWAP_ROUTER = IUniswapV2Router02(0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D);
    IUniswapV2Router02 public constant SUSHISWAP_ROUTER = IUniswapV2Router02(0xd9e1cE17f2641f24aE83637ab66a2cca9C378B9F);
    
    address private owner;
    uint256 private constant MAX_INT = 2**256 - 1;
    
    struct ArbitrageParams {
        address tokenA;
        address tokenB;
        uint256 amountIn;
        uint256 amountOutMinUniswap;
        uint256 amountOutMinSushiswap;
        bool uniswapFirst;
    }

    event ArbitrageExecuted(
        address indexed tokenA,
        address indexed tokenB,
        uint256 amountBorrowed,
        uint256 profit
    );
    
    event FlashLoanExecuted(
        address indexed asset,
        uint256 amount,
        uint256 premium
    );

    modifier onlyOwner() {
        require(msg.sender == owner, "Not authorized");
        _;
    }

    constructor(ILendingPoolAddressesProvider _addressProvider) {
        ADDRESSES_PROVIDER = _addressProvider;
        LENDING_POOL = ILendingPool(_addressProvider.getLendingPool());
        owner = msg.sender;
    }

    /**
     * @dev Initiates flash loan for arbitrage opportunity
     * @param params Arbitrage parameters including tokens and amounts
     */
    function executeArbitrage(ArbitrageParams calldata params) external onlyOwner {
        require(params.tokenA != address(0) && params.tokenB != address(0), "Invalid token addresses");
        require(params.amountIn > 0, "Amount must be greater than 0");
        
        address receiverAddress = address(this);
        address[] memory assets = new address[](1);
        uint256[] memory amounts = new uint256[](1);
        uint256[] memory modes = new uint256[](1);
        
        assets[0] = params.tokenA;
        amounts[0] = params.amountIn;
        modes[0] = 0; // No debt mode
        
        bytes memory encodedParams = abi.encode(params);
        
        LENDING_POOL.flashLoan(
            receiverAddress,
            assets,
            amounts,
            modes,
            address(this),
            encodedParams,
            0
        );
    }

    /**
     * @dev Called by Aave lending pool after flash loan is granted
     */
    function executeOperation(
        address[] calldata assets,
        uint256[] calldata amounts,
        uint256[] calldata premiums,
        address initiator,
        bytes calldata params
    ) external override returns (bool) {
        require(msg.sender == address(LENDING_POOL), "Caller must be lending pool");
        require(initiator == address(this), "Initiator must be this contract");
        
        ArbitrageParams memory arbParams = abi.decode(params, (ArbitrageParams));
        
        // Execute arbitrage logic
        uint256 profit = _performArbitrage(arbParams, amounts[0]);
        
        // Calculate total amount to repay (borrowed amount + premium)
        uint256 amountOwing = amounts[0].add(premiums[0]);
        require(profit > premiums[0], "Arbitrage not profitable");
        
        // Approve lending pool to pull the owed amount
        IERC20(assets[0]).safeApprove(address(LENDING_POOL), amountOwing);
        
        emit FlashLoanExecuted(assets[0], amounts[0], premiums[0]);
        emit ArbitrageExecuted(arbParams.tokenA, arbParams.tokenB, amounts[0], profit.sub(premiums[0]));
        
        return true;
    }

    /**
     * @dev Performs the actual arbitrage between Uniswap and SushiSwap
     */
    function _performArbitrage(
        ArbitrageParams memory params,
        uint256 flashLoanAmount
    ) private returns (uint256) {
        uint256 initialBalance = IERC20(params.tokenA).balanceOf(address(this));
        
        if (params.uniswapFirst) {
            // Trade on Uniswap first, then SushiSwap
            uint256 uniswapOutput = _swapOnUniswap(
                params.tokenA,
                params.tokenB,
                flashLoanAmount,
                params.amountOutMinUniswap
            );
            
            uint256 finalOutput = _swapOnSushiSwap(
                params.tokenB,
                params.tokenA,
                uniswapOutput,
                params.amountOutMinSushiswap
            );
            
            return finalOutput;
        } else {
            // Trade on SushiSwap first, then Uniswap
            uint256 sushiswapOutput = _swapOnSushiSwap(
                params.tokenA,
                params.tokenB,
                flashLoanAmount,
                params.amountOutMinSushiswap
            );
            
            uint256 finalOutput = _swapOnUniswap(
                params.tokenB,
                params.tokenA,
                sushiswapOutput,
                params.amountOutMinUniswap
            );
            
            return finalOutput;
        }
    }

    /**
     * @dev Executes swap on Uniswap
     */
    function _swapOnUniswap(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOutMin
    ) private returns (uint256) {
        IERC20(tokenIn).safeApprove(address(UNISWAP_ROUTER), amountIn);
        
        address[] memory path = new address[](2);
        path[0] = tokenIn;
        path[1] = tokenOut;
        
        uint256[] memory amounts = UNISWAP_ROUTER.swapExactTokensForTokens(
            amountIn,
            amountOutMin,
            path,
            address(this),
            block.timestamp + 300
        );
        
        return amounts[1];
    }

    /**
     * @dev Executes swap on SushiSwap
     */
    function _swapOnSushiSwap(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOutMin
    ) private returns (uint256) {
        IERC20(tokenIn).safeApprove(address(SUSHISWAP_ROUTER), amountIn);
        
        address[] memory path = new address[](2);
        path[0] = tokenIn;
        path[1] = tokenOut;
        
        uint256[] memory amounts = SUSHISWAP_ROUTER.swapExactTokensForTokens(
            amountIn,
            amountOutMin,
            path,
            address(this),
            block.timestamp + 300
        );
        
        return amounts[1];
    }

    /**
     * @dev Get quotes from both DEXs to calculate potential profit
     */
    function getArbitrageOpportunity(
        address tokenA,
        address tokenB,
        uint256 amountIn
    ) external view returns (
        uint256 uniswapToSushiProfit,
        uint256 sushiToUniswapProfit,
        bool isUniswapFirstProfitable
    ) {
        // Get Uniswap quotes
        address[] memory path = new address[](2);
        path[0] = tokenA;
        path[1] = tokenB;
        
        uint256[] memory uniswapAmountsOut = UNISWAP_ROUTER.getAmountsOut(amountIn, path);
        uint256[] memory sushiswapAmountsOut = SUSHISWAP_ROUTER.getAmountsOut(amountIn, path);
        
        // Calculate reverse path amounts
        path[0] = tokenB;
        path[1] = tokenA;
        
        uint256[] memory uniswapReverseAmounts = UNISWAP_ROUTER.getAmountsOut(
            uniswapAmountsOut[1], path
        );
        uint256[] memory sushiswapReverseAmounts = SUSHISWAP_ROUTER.getAmountsOut(
            sushiswapAmountsOut[1], path
        );
        
        // Calculate profits
        uniswapToSushiProfit = sushiswapReverseAmounts[1] > amountIn ? 
            sushiswapReverseAmounts[1].sub(amountIn) : 0;
        sushiToUniswapProfit = uniswapReverseAmounts[1] > amountIn ? 
            uniswapReverseAmounts[1].sub(amountIn) : 0;
            
        isUniswapFirstProfitable = uniswapToSushiProfit > sushiToUniswapProfit;
    }

    /**
     * @dev Emergency withdrawal function
     */
    function emergencyWithdraw(address token, uint256 amount) external onlyOwner {
        if (token == address(0)) {
            payable(owner).transfer(amount);
        } else {
            IERC20(token).safeTransfer(owner, amount);
        }
    }

    /**
     * @dev Transfer ownership
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "New owner cannot be zero address");
        owner = newOwner;
    }

    receive() external payable {}
}