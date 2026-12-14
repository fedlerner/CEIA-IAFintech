"""Carga del dataset público de Transfermarkt (dcaribou/transfermarkt-datasets, CC0).

Los archivos se bajan a `data/raw/` con:

    for f in players player_valuations appearances competitions; do
      curl -fLO https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/$f.csv.gz
    done
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import pandas as pd

DEFAULT_DIR = Path(__file__).resolve().parents[2] / "data" / "raw"

PLAYER_COLS = [
    "player_id", "name", "date_of_birth", "position", "sub_position", "foot",
    "height_in_cm", "country_of_citizenship",
]
VALUATION_COLS = ["player_id", "date", "market_value_in_eur", "player_club_domestic_competition_id"]
APPEARANCE_COLS = [
    "player_id", "date", "competition_id", "goals", "assists", "minutes_played",
    "yellow_cards", "red_cards",
]


@dataclass
class RawData:
    players: pd.DataFrame
    valuations: pd.DataFrame
    appearances: pd.DataFrame
    competitions: pd.DataFrame | None = None


def _read(path: Path, name: str, usecols: list[str] | None = None) -> pd.DataFrame:
    for candidate in (path / f"{name}.csv.gz", path / f"{name}.csv"):
        if candidate.exists():
            return pd.read_csv(candidate, usecols=usecols)
    raise FileNotFoundError(
        f"No encontré {name}.csv(.gz) en {path}. Ver las instrucciones de descarga en data.py."
    )


def load(path: Path | str = DEFAULT_DIR) -> RawData:
    path = Path(path)
    players = _read(path, "players", PLAYER_COLS)
    players["date_of_birth"] = pd.to_datetime(players["date_of_birth"], errors="coerce")

    valuations = _read(path, "player_valuations", VALUATION_COLS)
    valuations["date"] = pd.to_datetime(valuations["date"])

    appearances = _read(path, "appearances", APPEARANCE_COLS)
    appearances["date"] = pd.to_datetime(appearances["date"])

    try:
        competitions = _read(path, "competitions", ["competition_id", "name", "country_name"])
    except FileNotFoundError:
        competitions = None
    return RawData(players, valuations, appearances, competitions)
