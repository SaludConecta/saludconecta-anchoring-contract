import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import hre from "hardhat";

export interface DeploymentArtifact {
  contractName: string;
  address: string;
  chainId: number;
  anchorer: string;
  owner: string;
  deployedAt: string;
  abi: readonly unknown[];
}

export interface DeployOptions {
  deploymentsDir?: string;
  networkName?: string;
  anchorerAddress?: string;
}

export async function deployIntegrityAnchor(
  options: DeployOptions = {}
): Promise<{ deployment: DeploymentArtifact; outputPath: string }> {
  const connection = await hre.network.getOrCreate();
  const { ethers } = connection;

  const [deployer] = await ethers.getSigners();
  if (!deployer) {
    throw new Error("No deployer signer available for the active network.");
  }

  const initialAnchorer =
    options.anchorerAddress ?? process.env.ANCHORER_ADDRESS ?? deployer.address;

  const factory = await ethers.getContractFactory("IntegrityAnchor", deployer);
  const contract = await factory.deploy(initialAnchorer);
  await contract.waitForDeployment();

  const address = await contract.getAddress();
  const network = await ethers.provider.getNetwork();
  const artifact = await hre.artifacts.readArtifact("IntegrityAnchor");

  const deployment: DeploymentArtifact = {
    contractName: "IntegrityAnchor",
    address,
    chainId: Number(network.chainId),
    anchorer: initialAnchorer,
    owner: deployer.address,
    deployedAt: new Date().toISOString(),
    abi: artifact.abi,
  };

  const deploymentsDir =
    options.deploymentsDir ?? path.resolve(process.cwd(), "deployments");
  const networkName = options.networkName ?? connection.networkName;
  const outputPath = path.join(deploymentsDir, `${networkName}.json`);

  await mkdir(deploymentsDir, { recursive: true });
  await writeFile(outputPath, `${JSON.stringify(deployment, null, 2)}\n`, "utf8");

  return { deployment, outputPath };
}
