import { formatUnits, parseUnits } from "viem";

export const USD_DECIMALS = 6;
export const TOKEN_DECIMALS = 18;

export function usd(v: bigint | undefined, digits = 2): string {
  if (v === undefined) return "…";
  return Number(formatUnits(v, USD_DECIMALS)).toLocaleString("es-AR", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
}

export function tokens(v: bigint | undefined): string {
  if (v === undefined) return "…";
  return Number(formatUnits(v, TOKEN_DECIMALS)).toLocaleString("es-AR", { maximumFractionDigits: 2 });
}

export function parseUsd(s: string): bigint | null {
  try {
    const v = parseUnits(s.replace(/\./g, "").replace(",", ".") || "0", USD_DECIMALS);
    return v > 0n ? v : null;
  } catch {
    return null;
  }
}

export function eur(v: number): string {
  return v.toLocaleString("es-AR", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
}

export function shortAddr(a?: string): string {
  return a ? `${a.slice(0, 6)}…${a.slice(-4)}` : "";
}
