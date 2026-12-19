"""Construcción de features por valuación, sin fuga de información.

Cada fila es una valuación de Transfermarkt (jugador, fecha, valor). Las features usan
solo datos anteriores a la fecha: edad a esa fecha, perfil del jugador, liga del club en ese
momento y estadísticas de los partidos jugados en los 365 días previos.

El dataset no registra partidos de todas las ligas (por ejemplo, no tiene ninguno de las ligas
de Argentina, Brasil o Colombia). Cuando la liga del jugador no tiene partidos registrados en la
ventana, las estadísticas de rendimiento quedan vacías (NaN) en lugar de 0: "sin datos" no es lo
mismo que "no jugó". XGBoost trata los NaN de forma nativa.
"""

from __future__ import annotations

import numpy as np
import pandas as pd

from valuation.data import RawData

STAT_COLS = ["goals", "assists", "minutes_played", "yellow_cards", "red_cards", "games"]
CATEGORICAL = ["position", "sub_position", "foot", "league"]
NUMERIC = [
    "age", "height_in_cm",
    "games_365", "minutes_365", "goals_365", "assists_365", "yellow_365", "red_365",
    "goals_p90_365", "assists_p90_365", "minutes_share_365",
    "minutes_prev_365", "goals_prev_365",
    "days_since_last_game",
]
PERFORMANCE = [c for c in NUMERIC if c not in ("age", "height_in_cm")]
LAG_FEATURES = ["log_prev_value", "log_max_prev_value", "days_since_prev_value"]
TARGET = "log_value"


def _cumulative_stats(appearances: pd.DataFrame) -> pd.DataFrame:
    """Acumulados por jugador y fecha, para restar ventanas con merge_asof."""
    daily = (
        appearances.assign(games=1)
        .groupby(["player_id", "date"], as_index=False)[STAT_COLS]
        .sum()
        .sort_values(["player_id", "date"])
    )
    cum = daily.groupby("player_id")[STAT_COLS].cumsum().add_prefix("cum_")
    out = pd.concat([daily[["player_id", "date"]], cum], axis=1)
    out["last_game"] = out["date"]
    return out.sort_values("date")


def _stats_as_of(rows: pd.DataFrame, cum: pd.DataFrame, offset_days: int) -> pd.DataFrame:
    """Acumulados al día anterior a (fecha - offset), estrictamente en el pasado."""
    left = rows[["row_id", "player_id", "date"]].copy()
    left["asof"] = left["date"] - pd.Timedelta(days=offset_days) - pd.Timedelta(days=1)
    left = left.sort_values("asof")
    merged = pd.merge_asof(
        left, cum.rename(columns={"date": "cum_date"}),
        left_on="asof", right_on="cum_date", by="player_id", direction="backward",
    )
    cols = [f"cum_{c}" for c in STAT_COLS]
    merged[cols] = merged[cols].fillna(0)
    return merged.set_index("row_id")[cols + ["last_game"]]


def league_covered(rows: pd.DataFrame, appearances: pd.DataFrame, window_days: int = 365,
                   extra_coverage: dict | None = None) -> pd.Series:
    """True si la liga de la fila tiene partidos registrados en los `window_days` previos.

    `extra_coverage` marca ligas completadas por otra fuente (liga -> (desde, hasta)): sus
    partidos llegan con otros códigos de competición, así que se cubren por rango de fechas.
    """
    by_league = {k: np.sort(g.to_numpy()) for k, g in appearances.groupby("competition_id")["date"]}
    covered = pd.Series(False, index=rows.index)
    leagues = rows["league"].astype(str)
    for league, idx in rows.groupby(leagues).groups.items():
        dates = by_league.get(league)
        if dates is None:
            continue
        d = rows.loc[idx, "date"].to_numpy()
        lo = np.searchsorted(dates, d - np.timedelta64(window_days, "D"), side="left")
        hi = np.searchsorted(dates, d, side="left")  # estrictamente antes de la fecha
        covered.loc[idx] = hi > lo
    for league, (start, end) in (extra_coverage or {}).items():
        mask = (leagues == league) & (rows["date"] > start + pd.Timedelta(days=window_days // 2)) \
            & (rows["date"] <= end + pd.Timedelta(days=window_days // 2))
        covered |= mask
    return covered


def build(raw: RawData, min_date: str = "2014-07-01", min_value: float = 10_000) -> pd.DataFrame:
    """Devuelve una fila por valuación con features, target y metadatos."""
    val = raw.valuations.rename(columns={"player_club_domestic_competition_id": "league"})
    val = val[(val["date"] >= min_date) & (val["market_value_in_eur"] >= min_value)]
    val = val.dropna(subset=["league"]).sort_values(["player_id", "date"]).reset_index(drop=True)

    # Valor anterior del mismo jugador (para el modelo con rezago y la referencia ingenua).
    grp = val.groupby("player_id")
    val["prev_value"] = grp["market_value_in_eur"].shift(1)
    val["prev_date"] = grp["date"].shift(1)
    val["max_prev_value"] = grp["prev_value"].cummax()

    df = val.merge(raw.players, on="player_id", how="inner")
    df["row_id"] = np.arange(len(df))
    df["age"] = (df["date"] - df["date_of_birth"]).dt.days / 365.25
    df = df[df["age"].between(15, 45)]

    cum = _cumulative_stats(raw.appearances)
    now = _stats_as_of(df, cum, 0)
    year_ago = _stats_as_of(df, cum, 365)
    two_years_ago = _stats_as_of(df, cum, 730)

    stats = pd.DataFrame(index=df["row_id"])
    for c, short in [("games", "games"), ("minutes_played", "minutes"), ("goals", "goals"),
                     ("assists", "assists"), ("yellow_cards", "yellow"), ("red_cards", "red")]:
        stats[f"{short}_365"] = now[f"cum_{c}"] - year_ago[f"cum_{c}"]
    stats["minutes_prev_365"] = year_ago["cum_minutes_played"] - two_years_ago["cum_minutes_played"]
    stats["goals_prev_365"] = year_ago["cum_goals"] - two_years_ago["cum_goals"]
    # Por 90 minutos solo con al menos 270 minutos jugados, para no inflar muestras chicas.
    mins = stats["minutes_365"].where(stats["minutes_365"] >= 270)
    stats["goals_p90_365"] = (stats["goals_365"] * 90 / mins).fillna(0)
    stats["assists_p90_365"] = (stats["assists_365"] * 90 / mins).fillna(0)
    games = stats["games_365"].replace(0, np.nan)
    stats["minutes_share_365"] = (stats["minutes_365"] / (games * 90)).fillna(0)
    df = df.join(stats, on="row_id")
    df["days_since_last_game"] = (df["date"] - df["row_id"].map(now["last_game"])).dt.days
    df["league_covered"] = league_covered(df, raw.appearances, extra_coverage=raw.extra_coverage)
    df.loc[~df["league_covered"], PERFORMANCE] = np.nan

    df["log_prev_value"] = np.log(df["prev_value"])
    df["log_max_prev_value"] = np.log(df["max_prev_value"])
    df["days_since_prev_value"] = (df["date"] - df["prev_date"]).dt.days
    df[TARGET] = np.log(df["market_value_in_eur"])
    for c in CATEGORICAL:
        df[c] = df[c].astype("category")
    return df.drop(columns=["row_id"]).reset_index(drop=True)


def age_bucket(age: pd.Series) -> pd.Series:
    return pd.cut(age, [0, 21, 25, 29, 33, 100], labels=["<21", "21-24", "25-28", "29-32", "33+"],
                  right=False)


def temporal_split(df: pd.DataFrame, valid_from: str, test_from: str):
    """Separa por fecha: entrenamiento antes de valid_from, test desde test_from."""
    train = df[df["date"] < valid_from]
    valid = df[(df["date"] >= valid_from) & (df["date"] < test_from)]
    test = df[df["date"] >= test_from]
    return train, valid, test
