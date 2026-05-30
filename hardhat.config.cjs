require("@nomicfoundation/hardhat-toolbox");

const SEPOLIA_RPC_URL = "https://eth-sepolia.g.alchemy.com/v2/a6ANxIhbW6oMLrpQMiN6O";
const PRIVATE_KEY = "0xcc3baa3a252c5bd853acb91c2788cb4f723c793f752c5eb178e147b54cb3a651";
module.exports = {
  solidity: {
    compilers: [
      {
        version: "0.8.20",
        settings: {
          evmVersion: "cancun",
          optimizer: { enabled: true, runs: 200 }
        }
      },
      {
        version: "0.8.28",
        settings: {
          evmVersion: "cancun",
          optimizer: { enabled: true, runs: 200 }
        }
      }
    ]
  },
  networks: {
    sepolia: {
      url: SEPOLIA_RPC_URL,
      accounts: [PRIVATE_KEY]
    }
  }
};