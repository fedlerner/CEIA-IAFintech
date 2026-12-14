"""Entrena y evalúa los modelos de valuación y guarda métricas y gráficos.

Uso: python -m valuation.train [--data data/raw] [--out reports/valuacion]
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

from valuation import data, evaluate, explain, features, models

VALID_FROM = "2024-07-01"
TEST_FROM = "2025-07-01"


def run(data_dir: Path, out: Path, shap_sample: int = 3000) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    df = features.build(data.load(data_dir))
    train, valid, test = features.temporal_split(df, VALID_FROM, TEST_FROM)

    baseline = models.GroupMedianBaseline().fit(train)
    xgb_fund = models.train_xgb(train, valid, use_previous_value=False)
    xgb_lag = models.train_xgb(train, valid, use_previous_value=True)
    cols_fund = models.feature_columns(False)
    cols_lag = models.feature_columns(True)

    # Comparación principal: sin valor previo (valuar a un jugador por su perfil y rendimiento).
    preds = {
        "referencia_mediana": baseline.predict(test),
        "xgb_perfil_rendimiento": xgb_fund.predict(test[cols_fund]),
    }
    # Comparación secundaria: con el valor previo del jugador disponible.
    lag = test.dropna(subset=["log_prev_value"])
    preds_lag = {
        "persistencia": models.persistence_baseline(lag),
        "xgb_con_valor_previo": xgb_lag.predict(lag[cols_lag]),
    }

    tables = {
        "metricas_principal": evaluate.compare(test, preds),
        "metricas_con_valor_previo": evaluate.compare(lag, preds_lag),
        "por_edad": evaluate.by_segment(test, preds, "age_bucket"),
        "por_liga": evaluate.by_segment(test, preds, "league", top=15),
    }
    for name, t in tables.items():
        t.to_csv(out / f"{name}.csv", float_format="%.4f")

    # Valor predicho vs real (escala log).
    fig, ax = plt.subplots(figsize=(5.5, 5))
    y = test["market_value_in_eur"].to_numpy()
    ax.scatter(y, np.exp(preds["xgb_perfil_rendimiento"]), s=2, alpha=0.15)
    lims = [y.min(), y.max()]
    ax.plot(lims, lims, "k--", lw=1)
    ax.set(xscale="log", yscale="log", xlabel="Valor real (EUR)", ylabel="Valor predicho (EUR)",
           title="XGBoost (perfil y rendimiento), conjunto de test")
    fig.tight_layout()
    fig.savefig(out / "predicho_vs_real.png", dpi=130)
    plt.close(fig)

    sample = test.sample(min(shap_sample, len(test)), random_state=0)
    sv = explain.shap_values(xgb_fund, sample[cols_fund])
    explain.summary_plot(sv, sample[cols_fund], str(out / "shap_resumen.png"))
    imp = explain.importance(sv, cols_fund)
    imp.to_csv(out / "shap_importancia.csv", header=["mean_abs_shap"], float_format="%.4f")

    summary = {
        "filas": {"train": len(train), "valid": len(valid), "test": len(test)},
        "split": {"valid_desde": VALID_FROM, "test_desde": TEST_FROM},
        "iteraciones": {"perfil_rendimiento": int(xgb_fund.best_iteration),
                        "con_valor_previo": int(xgb_lag.best_iteration)},
        "principal": tables["metricas_principal"].to_dict(orient="index"),
        "con_valor_previo": tables["metricas_con_valor_previo"].to_dict(orient="index"),
        "shap_top10": imp.head(10).round(4).to_dict(),
    }
    (out / "resumen.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False))
    xgb_fund.save_model(out / "xgb_perfil_rendimiento.json")
    return summary


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--data", type=Path, default=root / "data" / "raw")
    ap.add_argument("--out", type=Path, default=root / "reports" / "valuacion")
    args = ap.parse_args()
    summary = run(args.data, args.out)
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
