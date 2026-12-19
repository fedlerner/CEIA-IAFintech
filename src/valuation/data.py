"""Carga del dataset público de Transfermarkt (dcaribou/transfermarkt-datasets, CC0).

Los archivos se bajan a `data/raw/` con:

    for f in players player_valuations appearances competitions; do
      curl -fLO https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/$f.csv.gz
    done
"""

from __future__ import annotations

import warnings
from dataclasses import dataclass, field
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


SUDAMERICA_FILE = "appearances_sudamerica"
SUDAMERICA_LEAGUES = ("ARG1", "BRA1", "COL1")


@dataclass
class RawData:
    players: pd.DataFrame
    valuations: pd.DataFrame
    appearances: pd.DataFrame
    competitions: pd.DataFrame | None = None
    # Ligas cuyos partidos se completaron con el scraper (scrape_sudamerica): liga -> (desde, hasta).
    extra_coverage: dict[str, tuple[pd.Timestamp, pd.Timestamp]] = field(default_factory=dict)


def _read(path: Path, name: str, usecols: list[str] | None = None) -> pd.DataFrame:
    for candidate in (path / f"{name}.csv.gz", path / f"{name}.csv"):
        if candidate.exists():
            return pd.read_csv(candidate, usecols=usecols)
    raise FileNotFoundError(
        f"No encontré {name}.csv(.gz) en {path}. Ver las instrucciones de descarga en data.py."
    )


def complete_leagues(valuations: pd.DataFrame, extra: pd.DataFrame, since: str = "2014-07-01",
                     min_share: float = 0.95) -> dict[str, tuple[pd.Timestamp, pd.Timestamp]]:
    """Ligas cuya descarga está completa: al menos `min_share` de sus jugadores valuados tienen
    partidos en el archivo. Una descarga parcial (`--limit`, `--leagues`) no marca la liga como
    cubierta, para no tomar como "no jugó" a los jugadores que no se bajaron.

    Devuelve liga -> (primer, último partido) de los jugadores de esa liga: el rango se calcula
    por liga, no con todo el archivo.
    """
    got = set(extra["player_id"].unique())
    out: dict[str, tuple[pd.Timestamp, pd.Timestamp]] = {}
    for league in SUDAMERICA_LEAGUES:
        sel = valuations[(valuations["player_club_domestic_competition_id"] == league)
                         & (valuations["date"] >= since)]
        target = set(sel["player_id"].unique())
        if target and len(target & got) / len(target) >= min_share:
            dates = extra.loc[extra["player_id"].isin(target), "date"]
            out[league] = (dates.min(), dates.max())
        elif target:
            warnings.warn(f"Descarga de partidos incompleta para {league}: no se marca como cubierta.",
                          stacklevel=2)
    return out


def load(path: Path | str = DEFAULT_DIR, include_sudamerica: bool = True) -> RawData:
    """Carga el dataset. Si existe `appearances_sudamerica.csv.gz` (ver scrape_sudamerica) y
    `include_sudamerica` es True, suma esos partidos y marca esas ligas como cubiertas."""
    path = Path(path)
    players = _read(path, "players", PLAYER_COLS)
    players["date_of_birth"] = pd.to_datetime(players["date_of_birth"], errors="coerce")

    valuations = _read(path, "player_valuations", VALUATION_COLS)
    valuations["date"] = pd.to_datetime(valuations["date"])

    appearances = _read(path, "appearances", APPEARANCE_COLS)
    appearances["date"] = pd.to_datetime(appearances["date"])

    extra_coverage: dict[str, tuple[pd.Timestamp, pd.Timestamp]] = {}
    if include_sudamerica and (path / f"{SUDAMERICA_FILE}.csv.gz").exists():
        extra = _read(path, SUDAMERICA_FILE, APPEARANCE_COLS)
        extra["date"] = pd.to_datetime(extra["date"])
        # Un jugador no juega dos partidos el mismo día: si el partido ya estaba (copas
        # europeas, Mundial de Clubes), queda el del dataset original.
        known = pd.MultiIndex.from_frame(appearances[["player_id", "date"]])
        extra = extra[~pd.MultiIndex.from_frame(extra[["player_id", "date"]]).isin(known)]
        appearances = pd.concat([appearances, extra], ignore_index=True)
        extra_coverage = complete_leagues(valuations, extra)

    try:
        competitions = _read(path, "competitions", ["competition_id", "name", "country_name"])
    except FileNotFoundError:
        competitions = None
    return RawData(players, valuations, appearances, competitions, extra_coverage)
