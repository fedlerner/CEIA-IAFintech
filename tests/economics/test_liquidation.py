from decimal import Decimal

import pytest

from economics import Deductions, effective_alpha, liquidate


def test_ejemplo_base_de_la_hoja_de_ruta():
    # 1.000.000 de tokens a US$ 1, venta en US$ 2.000.000, sin deducciones y alpha = 1.
    liq = liquidate(2_000_000, 1, 1_000_000, Deductions.none(), balances={"inv": 100})
    assert liq.value_per_token == Decimal(2)
    assert liq.payouts["inv"] == Decimal(200)
    assert liq.return_on(1) == Decimal(1)


def test_formula_con_deducciones_y_alpha_parcial():
    # V = (P - D) * alpha / N
    ded = Deductions(solidarity_rate="0.05", sell_on_rate="0.10", commission_rate="0.05",
                     fixed_costs=20_000)
    liq = liquidate(2_000_000, "0.4", 400_000, ded)
    d = Decimal(2_000_000) * Decimal("0.20") + 20_000
    assert liq.deductions == d
    assert liq.value_per_token == (Decimal(2_000_000) - d) * Decimal("0.4") / 400_000
    assert liq.to_token_holders + liq.to_club == liq.net_price


def test_solidaridad_fifa_por_defecto():
    liq = liquidate(1_000_000, 1, 1_000_000)
    assert liq.deductions_breakdown["solidaridad"] == Decimal(50_000)
    assert liq.value_per_token == Decimal("0.95")


def test_venta_por_debajo_del_aporte_genera_perdida():
    liq = liquidate(500_000, 1, 1_000_000, Deductions.none())
    assert liq.return_on(1) == Decimal("-0.5")


def test_deducciones_mayores_al_precio_no_dan_valor_negativo():
    liq = liquidate(10_000, 1, 1_000, Deductions(fixed_costs=50_000))
    assert liq.net_price == 0
    assert liq.value_per_token == 0


def test_los_pagos_nunca_superan_lo_distribuible():
    balances = {f"inv{i}": 1 for i in range(3)}
    liq = liquidate(100, 1, 3, Deductions.none(), balances=balances)
    assert sum(liq.payouts.values()) <= liq.to_token_holders


@pytest.mark.parametrize(
    "kwargs",
    [
        {"sale_price": -1, "alpha": 1, "tokens": 1},
        {"sale_price": 1, "alpha": 0, "tokens": 1},
        {"sale_price": 1, "alpha": "1.1", "tokens": 1},
        {"sale_price": 1, "alpha": 1, "tokens": 0},
    ],
)
def test_parametros_invalidos(kwargs):
    with pytest.raises(ValueError):
        liquidate(**kwargs)


def test_tasas_de_deduccion_invalidas():
    with pytest.raises(ValueError):
        Deductions(solidarity_rate="0.6", sell_on_rate="0.5")


def test_saldos_mayores_a_lo_emitido():
    with pytest.raises(ValueError):
        liquidate(100, 1, 10, balances={"a": 11})


def test_alpha_efectivo_si_no_se_llega_al_objetivo():
    # Igual que test_GM4_alphaProporcionalALoRecaudado en Foundry: 20 % de alpha, 80 % recaudado.
    a = effective_alpha("0.2", 800_000, 1_000_000)
    assert a == Decimal("0.16")
    liq = liquidate(5_000_000, a, 800_000, Deductions.none())
    assert liq.to_token_holders == Decimal(800_000)
    assert liq.value_per_token == Decimal(1)


def test_alpha_efectivo_invalido():
    with pytest.raises(ValueError):
        effective_alpha(1, 0, 100)


def test_parte_del_jugador_art_21bis():
    ded = Deductions(player_share_rate="0.05")
    liq = liquidate(1_000_000, 1, 1_000_000, ded)
    assert liq.deductions_breakdown["parte_del_jugador_21bis"] == Decimal(50_000)
    assert liq.value_per_token == Decimal("0.90")  # 5 % solidaridad + 5 % jugador
