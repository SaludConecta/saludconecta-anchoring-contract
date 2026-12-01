import { expect } from "chai";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import hre from "hardhat";
import {
  deployIntegrityAnchor,
  type DeploymentArtifact,
} from "../scripts/deploy-integrity-anchor.js";

describe("deployIntegrityAnchor script", function () {
  let tempDir: string;

  beforeEach(async function () {
    tempDir = await mkdtemp(path.join(os.tmpdir(), "integrity-anchor-deploy-"));
  });

  afterEach(async function () {
    await rm(tempDir, { recursive: true, force: true });
  });

  it("deploys IntegrityAnchor and writes a valid deployment JSON file", async function () {
    const { deployment, outputPath } = await deployIntegrityAnchor({
      deploymentsDir: tempDir,
      networkName: "localhost",
    });

    expect(outputPath).to.equal(path.join(tempDir, "localhost.json"));
    expect(deployment.contractName).to.equal("IntegrityAnchor");
    expect(deployment.address).to.match(/^0x[a-fA-F0-9]{40}$/);
    expect(deployment.chainId).to.equal(31337);
    expect(deployment.anchorer).to.equal(deployment.owner);
    expect(deployment.abi).to.be.an("array").and.not.be.empty;

    const raw = await readFile(outputPath, "utf8");
    const parsed = JSON.parse(raw) as DeploymentArtifact;
    expect(parsed.address).to.equal(deployment.address);
    expect(parsed.chainId).to.equal(31337);

    const abiFunctionNames = (parsed.abi as Array<{ type?: string; name?: string }>)
      .filter((entry) => entry.type === "function")
      .map((entry) => entry.name);
    expect(abiFunctionNames).to.include.members([
      "anchor",
      "getAnchor",
      "isAnchored",
      "setAnchorer",
      "owner",
      "anchorer",
    ]);
  });

  it("supports deploying with a custom anchorer address", async function () {
    const connection = await hre.network.getOrCreate();
    const [deployer, customAnchorer] = await connection.ethers.getSigners();

    const { deployment } = await deployIntegrityAnchor({
      deploymentsDir: tempDir,
      networkName: "localhost",
      anchorerAddress: customAnchorer.address,
    });

    expect(deployment.owner).to.equal(deployer.address);
    expect(deployment.anchorer).to.equal(customAnchorer.address);
  });
});
