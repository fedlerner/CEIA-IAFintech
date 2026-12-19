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
  // Formato es-AR: punto solo como separador de miles en grupos de tres ("1.000.000")
  // y coma decimal. Se valida antes de quitar los puntos, para que "1.2.3" no pase como 123.
  const raw = s.trim();
  if (!/^(\d+|\d{1,3}(\.\d{3})+)(,\d+)?$/.test(raw)) return null;
  const clean = raw.replace(/\./g, "").replace(",", ".");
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

/** Fecha y hora de un timestamp de la cadena, en la zona horaria del navegador y con reloj de
 *  24 horas (en es-AR, toLocaleString usa 12 horas sin a. m./p. m. y "11:32" es ambiguo). */
export function dateTime(t: bigint): string {
  return new Date(Number(t) * 1000).toLocaleString("es-AR", {
    day: "numeric", month: "numeric", year: "numeric",
    hour: "2-digit", minute: "2-digit", hourCycle: "h23", timeZoneName: "short",
  });
}

export function shortAddr(a?: string): string {
  return a ? `${a.slice(0, 6)}…${a.slice(-4)}` : "";
}
