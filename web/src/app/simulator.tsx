"use client";

import { useState } from "react";

// Misma fórmula que src/economics/liquidation.py y SaleDistributor.reportSale:
// V = (P − D) × α × recaudado / objetivo / N
export function Simulator() {
  const [p, setP] = useState(2_000_000);
  const [dPct, setDPct] = useState(5);
  const [alpha, setAlpha] = useState(100);
  const [raised, setRaised] = useState(1_000_000);
  const [target, setTarget] = useState(1_000_000);
  const [price, setPrice] = useState(1);
  const [mine, setMine] = useState(100);

  // Los mismos límites que aceptan los contratos: sin divisiones por cero ni porcentajes
  // fuera de rango.
  const nums = [p, dPct, alpha, raised, target, price, mine];
  const error =
    nums.some((v) => !Number.isFinite(v) || v < 0) ? "Los valores tienen que ser números no negativos." :
    target <= 0 || price <= 0 ? "El objetivo y el precio del token tienen que ser mayores que cero." :
    dPct > 100 || alpha > 100 ? "Los porcentajes van de 0 a 100." :
    raised > target ? "La campaña no puede recaudar más que el objetivo." : "";
  const effAlpha = error ? 0 : (alpha / 100) * (raised / target);
  const holders = error ? 0 : p * (1 - dPct / 100) * effAlpha;
  const funded = error ? 0 : raised / price; // tokens emitidos (N)
  const perToken = funded > 0 ? holders / funded : 0;

  const field = (label: string, v: number, set: (n: number) => void) => (
    <label className="small">
      <div className="muted">{label}</div>
      <input type="number" value={v} onChange={(e) => set(Number(e.target.value))} />
    </label>
  );
  const fmt = (v: number) => v.toLocaleString("es-AR", { maximumFractionDigits: 4 });

  return (
    <section className="card">
      <h2>Simulador de liquidación (sin billetera)</h2>
      <div className="muted small">
        V = (P − D) × α efectivo / N. Si la campaña juntó menos que el objetivo, α se reduce en
        proporción a lo recaudado y el resto queda para el club.
      </div>
      <div className="grid" style={{ marginTop: 12 }}>
        {field("Precio de venta P (US$)", p, setP)}
        {field("Deducciones D (% de P)", dPct, setDPct)}
        {field("α tokenizado (%)", alpha, setAlpha)}
        {field("Recaudado (US$)", raised, setRaised)}
        {field("Objetivo (US$)", target, setTarget)}
        {field("Precio del token (US$)", price, setPrice)}
        {field("Mis tokens", mine, setMine)}
      </div>
      {error && <div className="small bad" style={{ marginTop: 12 }}>{error}</div>}
      {!error && funded === 0 && <div className="small muted" style={{ marginTop: 12 }}>Sin aportes no se emiten tokens: no hay nada que liquidar.</div>}
      <div className="grid" style={{ marginTop: 12, opacity: error ? 0.4 : 1 }}>
        <div className="stat"><div className="label">α efectivo</div><div className="value">{fmt(effAlpha * 100)} %</div></div>
        <div className="stat"><div className="label">Para los tenedores</div><div className="value">US$ {fmt(holders)}</div></div>
        <div className="stat"><div className="label">Valor por token</div><div className="value">US$ {fmt(perToken)}</div></div>
        <div className="stat"><div className="label">Cobro por mis tokens</div><div className="value">US$ {fmt(perToken * mine)}</div></div>
      </div>
    </section>
  );
}
