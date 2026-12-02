import { deployIntegrityAnchor } from "./deploy-integrity-anchor.js";

async function main(): Promise<void> {
  const { deployment, outputPath } = await deployIntegrityAnchor();
  console.log(
    `IntegrityAnchor deployed at ${deployment.address} (chainId=${deployment.chainId}, anchorer=${deployment.anchorer})`
  );
  console.log(`Deployment artifact written to ${outputPath}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
