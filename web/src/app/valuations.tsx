"use client";

import { useEffect, useState } from "react";
import { eur } from "@/lib/format";

type Row = {
  jugador: string; liga: string; posicion: string; edad: number; fecha: string;
  partidos_365: number | null; valor_real_eur: number; valor_predicho_eur: number;
};

const LIGAS: Record<string, string> = {
  ARG1: "Argentina", BRA1: "Brasil", ES1: "España", GB1: "Inglaterra", IT1: "Italia",
};

export function Valuations() {
  const [rows, setRows] = useState<Row[]>([]);
  useEffect(() => {
    fetch("/valuaciones.json").then((r) => r.json()).then(setRows).catch(() => setRows([]));
  }, []);

  return (
    <section className="card">
      <h2>Valuación de jugadores con IA</h2>
      <div className="muted small">
        Predicciones del modelo XGBoost sobre el conjunto de test (valuaciones desde julio de 2025,
        que el modelo no vio al entrenar). Jugadores elegidos al azar entre los que valen al menos
        1 M de euros. La IA solo sugiere un valor de referencia: la liquidación usa siempre el precio
        real de venta.
      </div>
      <div style={{ overflowX: "auto", marginTop: 10 }}>
        <table>
          <thead>
            <tr>
              <th>Jugador</th><th>Liga</th><th className="num">Edad</th>
              <th className="num">Partidos (12 meses)</th><th className="num">Valor real</th>
              <th className="num">Predicho</th><th className="num">Error</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => {
              const err = r.valor_predicho_eur / r.valor_real_eur - 1;
              return (
                <tr key={r.jugador + r.fecha}>
                  <td>{r.jugador}</td>
                  <td>{LIGAS[r.liga] ?? r.liga}</td>
                  <td className="num">{r.edad.toFixed(0)}</td>
                  <td className="num">{r.partidos_365 ?? "s/d"}</td>
                  <td className="num">{eur(r.valor_real_eur)}</td>
                  <td className="num">{eur(r.valor_predicho_eur)}</td>
                  <td className={`num ${Math.abs(err) > 0.5 ? "bad" : Math.abs(err) > 0.25 ? "warn" : "ok"}`}>
                    {(err * 100).toFixed(0)} %
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      <p className="muted small">
        En el fútbol sudamericano el dataset casi no registra partidos (0 en los últimos 12 meses),
        así que el modelo se apoya solo en el perfil del jugador y subestima. Es la principal
        limitación señalada en el informe.
      </p>
    </section>
  );
}
