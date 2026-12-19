"""Exporta valuaciones de ejemplo para el prototipo web.

Usa el modelo guardado por `entrenar-valuacion` y el conjunto de test (valuaciones desde
2025-07-01), así que son predicciones fuera de la muestra de entrenamiento.

Uso: python -m valuation.export_demo [--data data/raw] [--model reports/valuacion/...]
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd
import xgboost as xgb

from valuation import data, features, models
from valuation.train import TEST_FROM

# Ligas y cantidad de jugadores por liga que se muestran en la demo. Se eligen al azar (con
# semilla fija) entre los que valen al menos 1 M de euros, para mostrar el error típico y no
# solo el de las figuras.
LEAGUES = {"ARG1": 6, "BRA1": 4, "ES1": 4, "GB1": 4, "IT1": 4}
MIN_VALUE = 1_000_000
SEED = 7


def run(data_dir: Path, model_path: Path, out: Path) -> list[dict]:
    df = features.build(data.load(data_dir))
    test = df[df["date"] >= TEST_FROM]
    latest = test.sort_values("date").groupby("player_id", observed=True).tail(1)

    model = xgb.XGBRegressor()
    model.load_model(model_path)
    cols = models.feature_columns(False)

    rows = []
    for league, n in LEAGUES.items():
        pool = latest[(latest["league"] == league) & (latest["market_value_in_eur"] >= MIN_VALUE)]
        top = pool.sample(min(n, len(pool)), random_state=SEED)
        top = top.sort_values("market_value_in_eur", ascending=False)
        pred = np.exp(model.predict(top[cols]))
        for (_, r), p in zip(top.iterrows(), pred, strict=True):
            rows.append({
                "jugador": r["name"],
                "liga": league,
                "posicion": str(r["position"]),
                "edad": round(float(r["age"]), 1),
                "fecha": r["date"].strftime("%Y-%m-%d"),
                "partidos_365": None if pd.isna(r["games_365"]) else int(r["games_365"]),
                "valor_real_eur": int(r["market_value_in_eur"]),
                "valor_predicho_eur": int(round(p, -3)),
            })
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(rows, indent=2, ensure_ascii=False))
    return rows


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--data", type=Path, default=root / "data" / "raw")
    ap.add_argument("--model", type=Path,
                    default=root / "reports" / "valuacion" / "xgb_perfil_rendimiento.json")
    ap.add_argument("--out", type=Path, default=root / "web" / "public" / "valuaciones.json")
    args = ap.parse_args()
    rows = run(args.data, args.model, args.out)
    print(f"{len(rows)} jugadores exportados a {args.out}")


if __name__ == "__main__":
    main()
