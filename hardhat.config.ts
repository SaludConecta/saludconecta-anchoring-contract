import { configVariable, defineConfig } from "hardhat/config";
import hardhatToolboxMochaEthersPlugin from "@nomicfoundation/hardhat-toolbox-mocha-ethers";

const anchorerPrivateKey = process.env.ANCHORER_PRIVATE_KEY;
const externalRpcUrl = process.env.RPC_URL;

export default defineConfig({
  plugins: [hardhatToolboxMochaEthersPlugin],
  solidity: {
    version: "0.8.28",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200,
      },
    },
  },
  networks: {
    localhost: {
      type: "http",
      url: "http://127.0.0.1:8545",
      chainId: 31337,
    },
    ...(externalRpcUrl && anchorerPrivateKey
      ? {
          external: {
            type: "http" as const,
            url: externalRpcUrl,
            accounts: [anchorerPrivateKey],
          },
        }
      : {}),
    // Public testnet. Values are resolved only when --network sepolia is used,
    // from environment variables or the Hardhat keystore (`npx hardhat keystore set`).
    // The deployer becomes the contract owner; keep its key off the anchoring service.
    sepolia: {
      type: "http",
      chainType: "l1",
      url: configVariable("SEPOLIA_RPC_URL"),
      chainId: 11155111,
      accounts: [configVariable("SEPOLIA_DEPLOYER_PRIVATE_KEY")],
    },
  },
});
