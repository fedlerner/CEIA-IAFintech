"""Casos particulares del ciclo de vida del pase (fase 2, punto 3).

Cada función traduce un evento deportivo a una liquidación con la fórmula base, para que
la lógica de reparto sea siempre la misma y quede concentrada en `liquidate`.
"""

from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal

from economics.liquidation import Deductions, Liquidation, liquidate
from economics.money import Number, to_decimal


def free_agent(alpha: Number, tokens: Number) -> Liquidation:
    """El jugador termina su contrato y se va libre: no hay venta y los tokens valen 0."""
    return liquidate(0, alpha, tokens, Deductions.none())


def loan(
    loan_fee: Number,
    alpha: Number,
    tokens: Number,
    deductions: Deductions | None = None,
) -> Liquidation:
    """Préstamo con cargo: se reparte el cargo, pero el token sigue vigente.

    Por defecto el préstamo no genera solidaridad, salvo que se pasen deducciones.
    """
    return liquidate(loan_fee, alpha, tokens, deductions or Deductions.none())


def injury_sale(
    market_value: Number,
    impairment: Number,
    alpha: Number,
    tokens: Number,
    deductions: Deductions | None = None,
) -> Liquidation:
    """Lesión grave: el valor de mercado cae en `impairment` (0.4 = pierde 40 %) antes de vender."""
    imp = to_decimal(impairment)
    if not (0 <= imp <= 1):
        raise ValueError("impairment debe estar en [0, 1]")
    sale_price = to_decimal(market_value) * (1 - imp)
    return liquidate(sale_price, alpha, tokens, deductions)


def swap(
    cash: Number,
    received_player_value: Number,
    alpha: Number,
    tokens: Number,
    deductions: Deductions | None = None,
) -> Liquidation:
    """Intercambio: el precio es el efectivo más la valuación del jugador que se recibe.

    La valuación del jugador recibido es la que provee el modelo de IA de la fase 4.
    """
    sale_price = to_decimal(cash) + to_decimal(received_player_value)
    return liquidate(sale_price, alpha, tokens, deductions)


@dataclass
class PartialSaleResult:
    liquidation: Liquidation
    remaining_alpha: Decimal


def partial_sale(
    sale_price: Number,
    fraction_sold: Number,
    alpha: Number,
    tokens: Number,
    deductions: Deductions | None = None,
) -> PartialSaleResult:
    """Venta parcial: el club vende una fracción de los derechos y conserva el resto.

    Los tenedores cobran su parte de lo vendido y mantienen alpha * (1 - fracción) sobre
    la próxima venta del jugador.
    """
    f = to_decimal(fraction_sold)
    if not (0 < f < 1):
        raise ValueError("La fracción vendida debe estar en (0, 1)")
    liq = liquidate(sale_price, alpha, tokens, deductions)
    return PartialSaleResult(liquidation=liq, remaining_alpha=to_decimal(alpha) * (1 - f))
