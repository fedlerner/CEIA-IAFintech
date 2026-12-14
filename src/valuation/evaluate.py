"""Métricas en euros: MAE, MAPE y error absoluto mediano, global y por segmento."""

from __future__ import annotations

import numpy as np
import pandas as pd

from valuation.features import age_bucket


def metrics(y_true_eur: np.ndarray, y_pred_eur: np.ndarray) -> dict[str, float]:
    err = np.abs(y_pred_eur - y_true_eur)
    return {
        "n": len(err),
        "MAE_EUR": float(err.mean()),
        "MedAE_EUR": float(np.median(err)),
        "MAPE": float((err / y_true_eur).mean()),
        "MdAPE": float(np.median(err / y_true_eur)),
    }


def compare(df: pd.DataFrame, predictions: dict[str, np.ndarray]) -> pd.DataFrame:
    """Tabla de métricas globales por modelo. Las predicciones están en log(valor)."""
    y = df["market_value_in_eur"].to_numpy()
    return pd.DataFrame({name: metrics(y, np.exp(p)) for name, p in predictions.items()}).T


def by_segment(df: pd.DataFrame, predictions: dict[str, np.ndarray], segment: str,
               top: int | None = None) -> pd.DataFrame:
    """MAE y MAPE por segmento ('age_bucket' o 'league') para cada modelo."""
    seg = age_bucket(df["age"]) if segment == "age_bucket" else df[segment].astype(str)
    y = df["market_value_in_eur"].to_numpy()
    rows = []
    for name, p in predictions.items():
        tmp = pd.DataFrame({"seg": seg.to_numpy(), "err": np.abs(np.exp(p) - y), "y": y})
        tmp["ape"] = tmp["err"] / tmp["y"]
        g = tmp.groupby("seg", observed=True).agg(n=("err", "size"), MAE_EUR=("err", "mean"),
                                                  MAPE=("ape", "mean"))
        g["modelo"] = name
        rows.append(g.reset_index())
    out = pd.concat(rows).pivot(index="seg", columns="modelo", values=["MAE_EUR", "MAPE"])
    counts = rows[0].set_index("seg")["n"]
    out.insert(0, ("n", ""), counts)
    if top:
        out = out.sort_values(("n", ""), ascending=False).head(top)
    return out
