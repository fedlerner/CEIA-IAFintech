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

  const n = target / price;
  const effAlpha = (alpha / 100) * Math.min(raised / target, 1);
  const holders = Math.max(p * (1 - dPct / 100), 0) * effAlpha;
  const perToken = n > 0 ? holders / (raised / price) : 0;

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
      <div className="grid" style={{ marginTop: 12 }}>
        <div className="stat"><div className="label">α efectivo</div><div className="value">{fmt(effAlpha * 100)} %</div></div>
        <div className="stat"><div className="label">Para los tenedores</div><div className="value">US$ {fmt(holders)}</div></div>
        <div className="stat"><div className="label">Valor por token</div><div className="value">US$ {fmt(perToken)}</div></div>
        <div className="stat"><div className="label">Cobro por mis tokens</div><div className="value">US$ {fmt(perToken * mine)}</div></div>
      </div>
    </section>
  );
}
