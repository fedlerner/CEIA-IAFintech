"""Explicabilidad con valores SHAP calculados por XGBoost (pred_contribs)."""

from __future__ import annotations

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import shap
import xgboost as xgb


def shap_values(model: xgb.XGBRegressor, X: pd.DataFrame) -> np.ndarray:
    """Contribuciones SHAP exactas para árboles; la última columna es el sesgo y se descarta."""
    dm = xgb.DMatrix(X, enable_categorical=True)
    return model.get_booster().predict(dm, pred_contribs=True)[:, :-1]


def importance(values: np.ndarray, columns: list[str]) -> pd.Series:
    return pd.Series(np.abs(values).mean(axis=0), index=columns).sort_values(ascending=False)


def summary_plot(values: np.ndarray, X: pd.DataFrame, path: str, max_display: int = 15) -> None:
    """Gráfico beeswarm de SHAP. Las categóricas se colorean por su código."""
    Xn = X.copy()
    for c in Xn.select_dtypes("category"):
        Xn[c] = Xn[c].cat.codes
    plt.figure()
    shap.summary_plot(values, Xn, max_display=max_display, show=False)
    plt.title("Impacto de cada variable sobre log(valor de mercado)")
    plt.tight_layout()
    plt.savefig(path, dpi=130)
    plt.close()
