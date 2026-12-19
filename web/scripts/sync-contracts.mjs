// Copia las ABI compiladas por Foundry y las direcciones desplegadas a src/lib/generated.ts.
// Uso: cd contracts && forge build && cd ../web && npm run sync
import { readFileSync, readdirSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// import.meta.dirname recién existe desde Node 20.11 y Next.js admite desde 20.9, así que se
// calcula el directorio con fileURLToPath.
const here = dirname(fileURLToPath(import.meta.url));

const contracts = join(here, "..", "..", "contracts");
const names = ["TestUSD", "KYCRegistry", "PlayerToken", "CampaignEscrow", "SaleDistributor", "DemoFaucet"];
const abis = {};
for (const n of names) {
  abis[n] = JSON.parse(readFileSync(join(contracts, "out", `${n}.sol`, `${n}.json`), "utf8")).abi;
}
const deployments = {};
const dir = join(contracts, "deployments");
if (existsSync(dir)) {
  for (const f of readdirSync(dir).filter((f) => f.endsWith(".json"))) {
    const d = JSON.parse(readFileSync(join(dir, f), "utf8"));
    // La red local (anvil, 31337) solo se incluye con LOCAL=1.
    if (d.chainId === 31337 && process.env.LOCAL !== "1") continue;
    deployments[d.chainId] = d;
  }
}
const out = `// Generado por scripts/sync-contracts.mjs. No editar a mano.
export const abis = ${JSON.stringify(abis, null, 2)} as const;

export const deployments: Record<number, {
  chainId: number; admin: \`0x\${string}\`; stablecoin: \`0x\${string}\`; kyc: \`0x\${string}\`;
  token: \`0x\${string}\`; escrow: \`0x\${string}\`; distributor: \`0x\${string}\`;
  faucet: \`0x\${string}\`; deadline: number;
}> = ${JSON.stringify(deployments, null, 2)};
`;
writeFileSync(join(here, "..", "src", "lib", "generated.ts"), out);
console.log("ABI de", names.length, "contratos y despliegues en redes", Object.keys(deployments).join(", ") || "(ninguna)");
