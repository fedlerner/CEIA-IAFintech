from decimal import Decimal

import pytest

from economics.liquidation import Deductions
from economics.scenarios import free_agent, injury_sale, loan, partial_sale, swap

N = 1_000_000


def test_jugador_libre_pierde_todo():
    liq = free_agent(1, N)
    assert liq.value_per_token == 0
    assert liq.return_on(1) == -1


def test_prestamo_reparte_el_cargo_sin_solidaridad():
    liq = loan(150_000, 1, N)
    assert liq.value_per_token == Decimal("0.15")


def test_prestamo_con_deducciones_explicitas():
    liq = loan(100_000, 1, N, Deductions(solidarity_rate=0, commission_rate="0.1"))
    assert liq.value_per_token == Decimal("0.09")


def test_lesion_grave_reduce_el_precio_de_venta():
    liq = injury_sale(2_000_000, "0.4", 1, N, Deductions.none())
    assert liq.sale_price == Decimal(1_200_000)
    assert liq.value_per_token == Decimal("1.2")


def test_lesion_con_impairment_invalido():
    with pytest.raises(ValueError):
        injury_sale(1, "1.5", 1, N)


def test_intercambio_valua_al_jugador_recibido():
    liq = swap(500_000, 1_200_000, 1, N, Deductions.none())
    assert liq.sale_price == Decimal(1_700_000)
    assert liq.value_per_token == Decimal("1.7")


def test_venta_parcial_conserva_alpha_remanente():
    res = partial_sale(1_000_000, "0.5", "0.8", N, Deductions.none())
    assert res.liquidation.value_per_token == Decimal("0.8")
    assert res.remaining_alpha == Decimal("0.4")


def test_venta_parcial_con_fraccion_invalida():
    with pytest.raises(ValueError):
        partial_sale(1, 1, 1, N)
