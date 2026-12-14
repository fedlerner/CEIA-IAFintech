"""Modelo de referencia y modelo de gradient boosting (XGBoost)."""

from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np
import pandas as pd
import xgboost as xgb

from valuation.features import CATEGORICAL, LAG_FEATURES, NUMERIC, TARGET, age_bucket


@dataclass
class GroupMedianBaseline:
    """Referencia simple: mediana del valor por liga, posición y tramo de edad.

    Si el grupo no existe en entrenamiento, cae a liga + posición, después a liga y por
    último a la mediana global.
    """

    levels: list[list[str]] = field(default_factory=lambda: [
        ["league", "position", "age_bucket"], ["league", "position"], ["league"],
    ])
    _tables: list[pd.Series] = field(default_factory=list, init=False)
    _global: float = field(default=0.0, init=False)

    @staticmethod
    def _prep(df: pd.DataFrame) -> pd.DataFrame:
        out = df[["league", "position"]].astype(str)
        out["age_bucket"] = age_bucket(df["age"]).astype(str)
        return out

    def fit(self, df: pd.DataFrame) -> GroupMedianBaseline:
        keys = self._prep(df)
        y = df[TARGET].to_numpy()
        self._tables = [pd.Series(y, index=pd.MultiIndex.from_frame(keys[lvl]) if len(lvl) > 1
                                  else keys[lvl[0]]).groupby(level=list(range(len(lvl)))).median()
                        for lvl in self.levels]
        self._global = float(np.median(y))
        return self

    def predict(self, df: pd.DataFrame) -> np.ndarray:
        keys = self._prep(df)
        pred = pd.Series(np.nan, index=df.index)
        for lvl, table in zip(self.levels, self._tables):
            idx = pd.MultiIndex.from_frame(keys[lvl]) if len(lvl) > 1 else pd.Index(keys[lvl[0]])
            vals = pd.Series(table.reindex(idx).to_numpy(), index=df.index)
            pred = pred.fillna(vals)
        return pred.fillna(self._global).to_numpy()


def persistence_baseline(df: pd.DataFrame) -> np.ndarray:
    """Referencia ingenua: el valor anterior del mismo jugador (si no hay, NaN)."""
    return df["log_prev_value"].to_numpy()


def feature_columns(use_previous_value: bool) -> list[str]:
    return NUMERIC + CATEGORICAL + (LAG_FEATURES if use_previous_value else [])


DEFAULT_PARAMS = dict(  # noqa: C408
    n_estimators=5000,
    learning_rate=0.05,
    max_depth=7,
    min_child_weight=5,
    subsample=0.8,
    colsample_bytree=0.8,
    reg_lambda=1.0,
    tree_method="hist",
    enable_categorical=True,
    max_cat_to_onehot=1,
    early_stopping_rounds=100,
    eval_metric="mae",
    random_state=42,
)


def train_xgb(train: pd.DataFrame, valid: pd.DataFrame, use_previous_value: bool = False,
              **params) -> xgb.XGBRegressor:
    """Entrena sobre log(valor) con early stopping en el conjunto de validación."""
    cols = feature_columns(use_previous_value)
    model = xgb.XGBRegressor(**{**DEFAULT_PARAMS, **params})
    model.fit(train[cols], train[TARGET], eval_set=[(valid[cols], valid[TARGET])], verbose=False)
    return model
