const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  console.log("Deployando com a conta:", deployer.address);

  // 1. MareToken
  const MareToken = await hre.ethers.getContractFactory("MareToken");
  const mareToken = await MareToken.deploy();
  await mareToken.waitForDeployment();
  const mareTokenAddress = await mareToken.getAddress();
  console.log("MareToken deployado em:", mareTokenAddress);

  // 2. SeloComunidade
  const SeloComunidade = await hre.ethers.getContractFactory("SeloComunidade");
  const seloComunidade = await SeloComunidade.deploy();
  await seloComunidade.waitForDeployment();
  const seloComunidadeAddress = await seloComunidade.getAddress();
  console.log("SeloComunidade deployado em:", seloComunidadeAddress);

  // 3. MareStaking (precisa do MareToken + Chainlink feed)
  const CHAINLINK_SEPOLIA = "0x694AA1769357215DE4FAC081bf1f309aDC325306";
  const MareStaking = await hre.ethers.getContractFactory("MareStaking");
  const mareStaking = await MareStaking.deploy(mareTokenAddress, CHAINLINK_SEPOLIA);
  await mareStaking.waitForDeployment();
  const mareStakingAddress = await mareStaking.getAddress();
  console.log("MareStaking deployado em:", mareStakingAddress);

  // 4. MareDAO (precisa dos três anteriores)
  const MareDAO = await hre.ethers.getContractFactory("MareDAO");
  const mareDAO = await MareDAO.deploy(mareTokenAddress, seloComunidadeAddress, mareStakingAddress);
  await mareDAO.waitForDeployment();
  const mareDAOAddress = await mareDAO.getAddress();
  console.log("MareDAO deployado em:", mareDAOAddress);

  // 5. Transfere ownership do MareToken para o MareStaking
  await mareToken.transferOwnership(mareStakingAddress);
  console.log("Ownership do MareToken transferida para MareStaking");

  console.log("\n--- ENDEREÇOS FINAIS ---");
  console.log("MareToken:     ", mareTokenAddress);
  console.log("SeloComunidade:", seloComunidadeAddress);
  console.log("MareStaking:   ", mareStakingAddress);
  console.log("MareDAO:       ", mareDAOAddress);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});