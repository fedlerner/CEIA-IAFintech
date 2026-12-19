import numpy as np
import pandas as pd
import pytest

pytest.importorskip("xgboost")

from valuation import evaluate, features, models
from valuation.data import RawData


@pytest.fixture
def raw():
    players = pd.DataFrame({
        "player_id": [1, 2],
        "name": ["A", "B"],
        "date_of_birth": pd.to_datetime(["2000-01-01", "1990-01-01"]),
        "position": ["Attack", "Defender"],
        "sub_position": ["Centre-Forward", "Centre-Back"],
        "foot": ["right", "left"],
        "height_in_cm": [180, 190],
        "country_of_citizenship": ["Argentina", "Spain"],
    })
    valuations = pd.DataFrame({
        "player_id": [1, 1, 2],
        "date": pd.to_datetime(["2020-01-01", "2021-01-01", "2021-01-01"]),
        "market_value_in_eur": [1_000_000, 3_000_000, 500_000],
        "player_club_domestic_competition_id": ["ARG1", "ES1", "ES1"],
    })
    appearances = pd.DataFrame({
        "player_id": [1, 1, 1, 2],
        # El partido del mismo día de la valuación no debe contarse (fuga de información).
        "date": pd.to_datetime(["2019-06-01", "2020-06-01", "2021-01-01", "2020-12-01"]),
        "competition_id": ["ARG1"] * 3 + ["ES1"],
        "goals": [1, 2, 5, 0],
        "assists": [0, 1, 0, 0],
        "minutes_played": [90, 300, 90, 90],
        "yellow_cards": [0, 0, 0, 1],
        "red_cards": [0, 0, 0, 0],
    })
    return RawData(players, valuations, appearances)


def test_features_sin_fuga_y_con_ventanas(raw):
    df = features.build(raw, min_date="2015-01-01").set_index(["player_id", "date"])
    row = df.loc[(1, pd.Timestamp("2021-01-01"))]
    assert row["games_365"] == 1  # solo el partido de 2020-06-01
    assert row["goals_365"] == 2
    assert row["minutes_365"] == 300
    assert row["goals_p90_365"] == pytest.approx(0.6)
    assert row["minutes_prev_365"] == 90  # el de 2019-06-01
    assert row["days_since_last_game"] == 214
    assert row["age"] == pytest.approx(21, abs=0.01)
    assert row["log_prev_value"] == pytest.approx(np.log(1_000_000))
    assert row["log_value"] == pytest.approx(np.log(3_000_000))


def test_liga_sin_partidos_registrados_queda_sin_datos(raw):
    # Jugador 2 valuado en una liga sin ningún partido en el dataset: rendimiento NaN, no 0.
    raw.valuations.loc[2, "player_club_domestic_competition_id"] = "BRA1"
    df = features.build(raw, min_date="2015-01-01").set_index(["player_id", "date"])
    row = df.loc[(2, pd.Timestamp("2021-01-01"))]
    assert not row["league_covered"]
    assert all(np.isnan(row[c]) for c in features.PERFORMANCE)
    assert row["age"] == pytest.approx(31, abs=0.01)
    assert df.loc[(1, pd.Timestamp("2021-01-01")), "league_covered"]


def test_primera_valuacion_no_tiene_valor_previo(raw):
    df = features.build(raw, min_date="2015-01-01").set_index(["player_id", "date"])
    assert np.isnan(df.loc[(2, pd.Timestamp("2021-01-01")), "log_prev_value"])


def test_por90_requiere_minutos_minimos(raw):
    df = features.build(raw, min_date="2015-01-01").set_index(["player_id", "date"])
    assert df.loc[(2, pd.Timestamp("2021-01-01")), "goals_p90_365"] == 0


def test_baseline_cae_a_niveles_mas_generales(raw):
    df = features.build(raw, min_date="2015-01-01")
    base = models.GroupMedianBaseline().fit(df)
    other = df.iloc[[0]].copy()
    other["league"] = pd.Categorical(["XX1"])
    assert base.predict(other)[0] == pytest.approx(np.median(df["log_value"]))
    assert base.predict(df.iloc[[0]])[0] == pytest.approx(df["log_value"].iloc[0])


def test_split_temporal(raw):
    df = features.build(raw, min_date="2015-01-01")
    train, valid, test = features.temporal_split(df, "2020-06-01", "2020-12-01")
    assert train["date"].max() < pd.Timestamp("2020-06-01")
    assert test["date"].min() >= pd.Timestamp("2020-12-01")
    assert len(train) + len(valid) + len(test) == len(df)


def test_metricas():
    m = evaluate.metrics(np.array([100.0, 200.0]), np.array([110.0, 100.0]))
    assert m["MAE_EUR"] == 55
    assert m["MAPE"] == pytest.approx((0.1 + 0.5) / 2)
