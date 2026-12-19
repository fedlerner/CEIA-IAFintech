"""Descarga los partidos de los jugadores de ligas sudamericanas desde Transfermarkt.

El dataset público (transfermarkt-datasets) no registra partidos de las ligas de Argentina,
Brasil ni Colombia. Este script baja, para cada jugador con alguna valuación en esas ligas,
su historial de partidos con un único pedido por jugador al mismo endpoint que usa el scraper
del autor del dataset (github.com/dcaribou/transfermarkt-scraper), y lo guarda en el formato
de `appearances.csv.gz`, con los mismos `player_id`.

Uso académico, a ritmo lento (un pedido cada `--delay` segundos) y reanudable: las respuestas
crudas quedan en `data/raw/tm_partidos/` y una corrida interrumpida retoma donde quedó.

    python -m valuation.scrape_sudamerica            # descarga y convierte
    python -m valuation.scrape_sudamerica --limit 5  # prueba con 5 jugadores

Usa el cliente `impit` (el mismo que usa el scraper, imita un navegador) si está instalado;
si no, `urllib`. No depende de pandas.
"""

from __future__ import annotations

import argparse
import csv
import gzip
import json
import random
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

BASE_URL = "https://www.transfermarkt.co.uk/ceapi/performance-game/{player_id}"
LEAGUES = ("ARG1", "BRA1", "COL1")
OUT_COLS = [
    "game_id", "player_id", "date", "competition_id", "season", "club_id", "goals", "assists",
    "minutes_played", "yellow_cards", "red_cards",
]


def target_players(raw_dir: Path, leagues: tuple[str, ...], since: str) -> list[int]:
    ids: set[int] = set()
    with gzip.open(raw_dir / "player_valuations.csv.gz", "rt", newline="") as f:
        for row in csv.DictReader(f):
            if row["player_club_domestic_competition_id"] in leagues and row["date"] >= since:
                ids.add(int(row["player_id"]))
    return sorted(ids)


def _client():
    try:
        from impit import Client  # type: ignore[import-not-found]

        client = Client(browser="chrome", timeout=30)

        def get(url: str) -> tuple[int, bytes]:
            r = client.get(url)
            return r.status_code, r.content
    except ImportError:
        import urllib.error
        import urllib.request

        def get(url: str) -> tuple[int, bytes]:
            req = urllib.request.Request(url, headers={
                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/537.36 "
                              "(KHTML, like Gecko) Chrome/131.0 Safari/537.36",
                "Accept": "application/json",
            })
            try:
                with urllib.request.urlopen(req, timeout=30) as r:
                    return r.status, r.read()
            except urllib.error.HTTPError as e:
                return e.code, e.read()
    return get


def download(ids: list[int], cache: Path, delay: float, max_failures: int = 10) -> None:
    cache.mkdir(parents=True, exist_ok=True)
    get = _client()
    pending = [i for i in ids if not (cache / f"{i}.json").exists()]
    print(f"{len(ids)} jugadores, {len(ids) - len(pending)} ya descargados, {len(pending)} pendientes",
          flush=True)
    failures = 0
    for n, pid in enumerate(pending, 1):
        try:
            status, body = get(BASE_URL.format(player_id=pid))
        except Exception as e:  # noqa: BLE001 - red caída o timeout: cuenta como falla y sigue
            status, body = 0, repr(e).encode()
        try:
            data = json.loads(body)
        except json.JSONDecodeError:
            data = None
        if status == 200 and isinstance(data, dict) and data.get("success") is True:
            (cache / f"{pid}.json").write_bytes(body)
            failures = 0
        else:
            failures += 1
            print(f"  jugador {pid}: status {status}, {body[:100]!r}", flush=True)
            if failures >= max_failures:
                sys.exit(f"{failures} fallas seguidas (¿bloqueo?). Corté; se puede retomar después.")
            time.sleep(delay * 10)
        if n % 50 == 0:
            print(f"  {n}/{len(pending)}", flush=True)
        time.sleep(delay * random.uniform(0.75, 1.25))


def convert(cache: Path, out: Path) -> int:
    rows = 0
    with gzip.open(out, "wt", newline="") as f:
        w = csv.DictWriter(f, fieldnames=OUT_COLS)
        w.writeheader()
        for path in sorted(cache.glob("*.json")):
            pid = int(path.stem)
            data = json.loads(path.read_bytes())
            for perf in (data.get("data") or {}).get("performance", []):
                game = perf["gameInformation"]
                stats = perf["statistics"]
                if stats["generalStatistics"].get("participationState") != "played":
                    continue
                goals = stats.get("goalStatistics") or {}
                cards = stats.get("cardStatistics") or {}
                minutes = (stats.get("playingTimeStatistics") or {}).get("playedMinutes") or 0
                red = (cards.get("redCardNet") or 0) + (cards.get("yellowRedCardNet") or 0)
                date = datetime.fromisoformat(game["date"]["dateTimeUTC"].replace("Z", "+00:00"))
                w.writerow({
                    "game_id": game["gameId"],
                    "player_id": pid,
                    "date": date.astimezone(timezone.utc).date().isoformat(),
                    "competition_id": game["competitionId"],
                    "season": game.get("seasonId"),
                    "club_id": perf["clubsInformation"]["club"]["clubId"],
                    "goals": goals.get("goalsScoredTotal") or 0,
                    "assists": goals.get("assists") or 0,
                    "minutes_played": minutes,
                    "yellow_cards": cards.get("yellowCardNet") or 0,
                    "red_cards": red,
                })
                rows += 1
    return rows


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--data", type=Path, default=root / "data" / "raw")
    ap.add_argument("--leagues", nargs="+", default=list(LEAGUES))
    ap.add_argument("--since", default="2014-07-01", help="valuaciones desde esta fecha")
    ap.add_argument("--delay", type=float, default=2.0, help="segundos entre pedidos")
    ap.add_argument("--limit", type=int, default=None, help="solo los primeros N jugadores")
    ap.add_argument("--solo-convertir", action="store_true", help="no descarga, solo convierte")
    args = ap.parse_args()

    cache = args.data / "tm_partidos"
    if not args.solo_convertir:
        ids = target_players(args.data, tuple(args.leagues), args.since)
        download(ids[: args.limit] if args.limit else ids, cache, args.delay)
    out = args.data / "appearances_sudamerica.csv.gz"
    n = convert(cache, out)
    print(f"{n} partidos guardados en {out}")


if __name__ == "__main__":
    main()
