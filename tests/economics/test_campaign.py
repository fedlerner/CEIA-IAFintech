from decimal import Decimal

import pytest

from economics import Campaign, CampaignStatus


def test_campania_exitosa_emite_tokens_proporcionales():
    c = Campaign(target=1_000_000, min_raise=800_000, token_price=1)
    c.contribute("a", 600_000)
    c.contribute("b", 300_000)
    r = c.close()
    assert r.status is CampaignStatus.SUCCEEDED
    assert r.tokens_issued == Decimal(900_000)
    assert r.balances == {"a": Decimal(600_000), "b": Decimal(300_000)}
    assert r.refunds == {}


def test_campania_fallida_devuelve_los_aportes():
    c = Campaign(target=1_000_000, min_raise=800_000)
    c.contribute("a", 500_000)
    c.contribute("a", 100_000)
    r = c.close()
    assert r.status is CampaignStatus.FAILED
    assert r.tokens_issued == 0
    assert r.refunds == {"a": Decimal(600_000)}


def test_precio_de_token_distinto_de_uno():
    c = Campaign(target=1_000, min_raise=1_000, token_price="0.5")
    c.contribute("a", 1_000)
    assert c.close().balances["a"] == Decimal(2_000)


def test_aporte_que_excede_el_objetivo_se_recorta():
    c = Campaign(target=1_000, min_raise=500)
    assert c.contribute("a", 1_500) == Decimal(1_000)
    with pytest.raises(RuntimeError):
        c.contribute("b", 1)


def test_no_se_puede_aportar_ni_cerrar_dos_veces():
    c = Campaign(target=1_000, min_raise=500)
    c.contribute("a", 600)
    c.close()
    with pytest.raises(RuntimeError):
        c.contribute("b", 10)
    with pytest.raises(RuntimeError):
        c.close()


@pytest.mark.parametrize("kwargs", [
    {"target": 100, "min_raise": 200},
    {"target": 100, "min_raise": 0},
    {"target": 100, "min_raise": 50, "token_price": 0},
])
def test_parametros_invalidos(kwargs):
    with pytest.raises(ValueError):
        Campaign(**kwargs)


def test_aporte_no_positivo():
    with pytest.raises(ValueError):
        Campaign(target=100, min_raise=50).contribute("a", 0)
