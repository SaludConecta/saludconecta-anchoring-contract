import { defineConfig } from "hardhat/config";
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
  },
});
