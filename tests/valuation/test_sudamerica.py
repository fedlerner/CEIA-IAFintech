import csv
import gzip
import json

import pandas as pd
import pytest

from valuation import data, features, scrape_sudamerica


def _perf(game_id, date, comp, minutes, goals=0, state="played"):
    return {
        "gameInformation": {"gameId": game_id, "competitionId": comp, "seasonId": 2025,
                            "date": {"dateTimeUTC": date}},
        "clubsInformation": {"club": {"clubId": 189}, "opponent": {"clubId": 1418}},
        "statistics": {
            "generalStatistics": {"participationState": state},
            "playingTimeStatistics": {"playedMinutes": minutes},
            "goalStatistics": {"goalsScoredTotal": goals, "assists": None},
            "cardStatistics": {"yellowCardNet": 1},
        },
    }


@pytest.fixture
def raw_dir(tmp_path):
    def write(name, rows):
        with gzip.open(tmp_path / f"{name}.csv.gz", "wt", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]))
            w.writeheader()
            w.writerows(rows)

    write("players", [{"player_id": 7, "name": "X", "date_of_birth": "2000-01-01",
                       "position": "Midfield", "sub_position": "Central Midfield", "foot": "right",
                       "height_in_cm": 175, "country_of_citizenship": "Argentina"}])
    write("player_valuations", [
        {"player_id": 7, "date": "2026-03-05", "market_value_in_eur": 5_000_000,
         "player_club_domestic_competition_id": "ARG1"},
    ])
    write("appearances", [{"player_id": 7, "date": "2025-08-01", "competition_id": "CL",
                           "goals": 0, "assists": 0, "minutes_played": 90, "yellow_cards": 0,
                           "red_cards": 0}])
    cache = tmp_path / "tm_partidos"
    cache.mkdir()
    payload = {"success": True, "data": {"performance": [
        _perf(1, "2025-02-01T20:00:00Z", "AR1N", 90, goals=1),
        _perf(2, "2025-08-01T23:30:00Z", "AR1N", 90),  # mismo día que el de CL: no se duplica
        _perf(3, "2026-03-01T22:00:00Z", "A1P2", 45),
        _perf(4, "2026-03-08T22:00:00Z", "A1P2", 0, state="notInSquad"),
    ]}}
    (cache / "7.json").write_text(json.dumps(payload))
    return tmp_path


def test_convertir_y_cargar(raw_dir):
    n = scrape_sudamerica.convert(raw_dir / "tm_partidos", raw_dir / "appearances_sudamerica.csv.gz")
    assert n == 3  # el partido sin participación no cuenta
    raw = data.load(raw_dir)
    assert len(raw.appearances) == 3  # 1 original + 2 nuevos (el del 2025-08-01 ya estaba)
    assert set(raw.extra_coverage) == {"ARG1"}  # BRA1 y COL1 no tienen jugadores valuados
    row = features.build(raw, min_date="2015-01-01").iloc[0]
    assert row["league_covered"]
    assert row["games_365"] == 2  # 2025-08-01 (CL) y 2026-03-01
    assert row["minutes_365"] == 135


def test_descarga_parcial_no_marca_cobertura(raw_dir):
    scrape_sudamerica.convert(raw_dir / "tm_partidos", raw_dir / "appearances_sudamerica.csv.gz")
    # Otro jugador valuado en BRA1 que no se descargó: la liga BRA1 queda incompleta.
    vals = raw_dir / "player_valuations.csv.gz"
    with gzip.open(vals, "at", newline="") as f:
        f.write("8,2026-03-05,1000000,BRA1\n")
    with pytest.warns(UserWarning, match="BRA1"):
        raw = data.load(raw_dir)
    assert "BRA1" not in raw.extra_coverage
    assert "ARG1" in raw.extra_coverage


def test_respuesta_sin_exito_no_se_guarda(tmp_path, monkeypatch):
    body = json.dumps({"success": False, "data": None}).encode()
    monkeypatch.setattr(scrape_sudamerica, "_client", lambda: lambda url: (200, body))
    monkeypatch.setattr(scrape_sudamerica.time, "sleep", lambda s: None)
    with pytest.raises(SystemExit):
        scrape_sudamerica.download([1], tmp_path / "cache", delay=0, max_failures=1)
    assert not (tmp_path / "cache" / "1.json").exists()


def test_error_de_red_cuenta_como_falla_y_sigue(tmp_path, monkeypatch):
    ok = json.dumps({"success": True, "data": {"performance": []}}).encode()

    def get(url):
        if url.endswith("/1"):
            raise TimeoutError("timeout")
        return 200, ok

    monkeypatch.setattr(scrape_sudamerica, "_client", lambda: get)
    monkeypatch.setattr(scrape_sudamerica.time, "sleep", lambda s: None)
    scrape_sudamerica.download([1, 2], tmp_path / "cache", delay=0)
    assert not (tmp_path / "cache" / "1.json").exists()
    assert (tmp_path / "cache" / "2.json").exists()


def test_rango_de_cobertura_por_liga():
    vals = pd.DataFrame({
        "player_id": [1, 2], "date": pd.to_datetime(["2020-01-01", "2020-01-01"]),
        "player_club_domestic_competition_id": ["ARG1", "BRA1"],
    })
    extra = pd.DataFrame({"player_id": [1, 2, 2],
                          "date": pd.to_datetime(["2019-01-01", "2018-01-01", "2026-01-01"])})
    cov = data.complete_leagues(vals, extra)
    assert cov["ARG1"] == (pd.Timestamp("2019-01-01"), pd.Timestamp("2019-01-01"))
    assert cov["BRA1"][1] == pd.Timestamp("2026-01-01")


def test_sin_archivo_sudamerica_la_liga_queda_sin_datos(raw_dir):
    raw = data.load(raw_dir)
    row = features.build(raw, min_date="2015-01-01").iloc[0]
    assert not row["league_covered"]
    assert pd.isna(row["games_365"])
