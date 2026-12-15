import { createConfig, http, injected } from "wagmi";
import { baseSepolia, foundry } from "wagmi/chains";

// Base Sepolia es la red de la demo pública; foundry (anvil) sirve para probar en forma local.
export const config = createConfig({
  chains: [baseSepolia, foundry],
  connectors: [injected()],
  transports: {
    [baseSepolia.id]: http(process.env.NEXT_PUBLIC_BASE_SEPOLIA_RPC ?? "https://sepolia.base.org"),
    [foundry.id]: http("http://127.0.0.1:8545"),
  },
  ssr: true,
});

// NEXT_PUBLIC_CHAIN=local apunta la página a anvil (pruebas locales).
export const DEMO_CHAIN = process.env.NEXT_PUBLIC_CHAIN === "local" ? foundry : baseSepolia;
export type SupportedChainId = (typeof config)["chains"][number]["id"];

declare module "wagmi" {
  interface Register {
    config: typeof config;
  }
}
