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

/** Convierte un importe escrito en formato es-AR ("1.000,5") a unidades enteras. Devuelve
 *  `null` si el texto no es un número no negativo; el cero es válido. */
export function parseAmount(s: string, decimals: number): bigint | null {
  const clean = s.trim().replace(/\./g, "").replace(",", ".");
  if (!/^\d+(\.\d+)?$/.test(clean)) return null;
  try {
    return parseUnits(clean, decimals);
  } catch {
    return null;
  }
}

/** Importe en tUSD estrictamente positivo (para aportes). */
export function parseUsd(s: string): bigint | null {
  const v = parseAmount(s, USD_DECIMALS);
  return v !== null && v > 0n ? v : null;
}

export function eur(v: number): string {
  return v.toLocaleString("es-AR", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
}

export function shortAddr(a?: string): string {
  return a ? `${a.slice(0, 6)}…${a.slice(-4)}` : "";
}
