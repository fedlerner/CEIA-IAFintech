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
