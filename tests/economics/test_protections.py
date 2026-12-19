from datetime import date
from decimal import Decimal

import pytest

from economics import InvestorProtections


def make():
    return InvestorProtections(token_price=1, min_sale_price=1_500_000)


def test_venta_sobre_el_piso_no_requiere_aprobacion():
    p = make()
    assert not p.sale_requires_approval(2_000_000)
    assert p.sale_approved(2_000_000, votes_for=0, tokens=1_000_000)


def test_venta_bajo_el_piso_requiere_quorum():
    p = make()
    assert p.sale_requires_approval(1_000_000)
    assert not p.sale_approved(1_000_000, votes_for=500_000, tokens=1_000_000)
    assert p.sale_approved(1_000_000, votes_for=500_001, tokens=1_000_000)


def test_aceptar_menos_que_la_mejor_oferta_informada_requiere_aprobacion():
    p = make()
    p.disclose_offer("Club X", 2_500_000, date(2027, 1, 10))
    p.disclose_offer("Club Y", 2_000_000, date(2027, 1, 12))
    assert p.best_offer.bidder == "Club X"
    assert p.sale_requires_approval(2_000_000)
    assert not p.sale_requires_approval(2_500_000)


def test_precio_de_recompra_capitalizado():
    p = make()
    assert p.buyback_price(0) == Decimal(1)
    assert p.buyback_price(2) == Decimal("1.1664")
    assert p.buyback_price("0.5") == Decimal("1.04")


def test_recompra_con_anios_negativos():
    with pytest.raises(ValueError):
        make().buyback_price(-1)


@pytest.mark.parametrize("kwargs", [
    {"token_price": 0},
    {"min_sale_price": -1},
    {"buyback_annual_rate": "-0.01"},
    {"approval_quorum": 1},
    {"approval_quorum": "-0.1"},
])
def test_parametros_invalidos_se_rechazan(kwargs):
    params = {"token_price": 1, "min_sale_price": 1_500_000, **kwargs}
    with pytest.raises(ValueError):
        InvestorProtections(**params)


@pytest.mark.parametrize("votes, tokens", [(1, 0), (-1, 10), (11, 10)])
def test_votacion_invalida_se_rechaza(votes, tokens):
    with pytest.raises(ValueError):
        make().sale_approved(1_000_000, votes_for=votes, tokens=tokens)


def test_oferta_no_positiva_se_rechaza():
    with pytest.raises(ValueError):
        make().disclose_offer("Club Z", 0, date(2027, 1, 10))
