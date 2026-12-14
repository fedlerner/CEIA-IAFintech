"""Cálculo de liquidación por token: V = (P - D) * alpha / N."""

from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal

from economics.money import TOKEN_VALUE_QUANTUM, Number, round_down, to_decimal

# Mecanismo de solidaridad FIFA: 5 % de la transferencia va a los clubes formadores.
FIFA_SOLIDARITY_RATE = Decimal("0.05")
# RSTP 2027, art. 21bis: 5 % para jugadores que ganan menos de 150.000 euros por año.
FIFA_PLAYER_SHARE_RATE = Decimal("0.05")


@dataclass
class Deductions:
    """Deducciones sobre el precio de venta, expresadas como tasa sobre P o monto fijo.

    solidarity_rate: mecanismo de solidaridad (por defecto 5 %, se puede poner 0).
    player_share_rate: parte del jugador por el art. 21bis del RSTP 2027 (5 % si gana menos de
        150.000 euros por año; por defecto 0).
    sell_on_rate: porcentajes de futuras ventas ya cedidos a clubes anteriores.
    commission_rate: comisiones de intermediarios sobre el precio.
    fixed_costs: otros costos fijos de la operación (gastos legales, impuestos, etc.).
    """

    solidarity_rate: Number = FIFA_SOLIDARITY_RATE
    player_share_rate: Number = 0
    sell_on_rate: Number = 0
    commission_rate: Number = 0
    fixed_costs: Number = 0

    def __post_init__(self) -> None:
        self.solidarity_rate = to_decimal(self.solidarity_rate)
        self.player_share_rate = to_decimal(self.player_share_rate)
        self.sell_on_rate = to_decimal(self.sell_on_rate)
        self.commission_rate = to_decimal(self.commission_rate)
        self.fixed_costs = to_decimal(self.fixed_costs)
        rates = (self.solidarity_rate, self.player_share_rate, self.sell_on_rate, self.commission_rate)
        if any(r < 0 for r in rates) or sum(rates) > 1:
            raise ValueError("Las tasas deben ser no negativas y sumar como máximo 1")
        if self.fixed_costs < 0:
            raise ValueError("Los costos fijos no pueden ser negativos")

    @classmethod
    def none(cls) -> Deductions:
        return cls(solidarity_rate=0)

    def breakdown(self, sale_price: Decimal) -> dict[str, Decimal]:
        return {
            "solidaridad": sale_price * self.solidarity_rate,
            "parte_del_jugador_21bis": sale_price * self.player_share_rate,
            "futuras_ventas_cedidas": sale_price * self.sell_on_rate,
            "comisiones": sale_price * self.commission_rate,
            "costos_fijos": self.fixed_costs,
        }

    def total(self, sale_price: Number) -> Decimal:
        return sum(self.breakdown(to_decimal(sale_price)).values(), Decimal(0))


def effective_alpha(alpha: Number, raised: Number, target: Number) -> Decimal:
    """Porcentaje del pase que corresponde a los tenedores si la campaña no llegó al objetivo.

    La campaña ofrece alpha a cambio de `target`. Si cierra con `raised` (entre el mínimo y el
    objetivo), los inversores financiaron solo esa fracción y el resto de alpha queda para el
    club. Es la misma regla que aplica `SaleDistributor` (hallazgo G-M4 de la fase 5).
    """
    a, r, t = to_decimal(alpha), to_decimal(raised), to_decimal(target)
    if not (0 < r <= t):
        raise ValueError("Lo recaudado debe ser positivo y no superar el objetivo")
    return a * r / t


@dataclass
class Liquidation:
    sale_price: Decimal
    deductions: Decimal
    deductions_breakdown: dict[str, Decimal]
    net_price: Decimal
    alpha: Decimal
    tokens: Decimal
    value_per_token: Decimal
    to_token_holders: Decimal
    to_club: Decimal
    payouts: dict[str, Decimal] = field(default_factory=dict)

    def return_on(self, token_price: Number) -> Decimal:
        """Rendimiento por token respecto del precio de emisión (0.5 = +50 %)."""
        return self.value_per_token / to_decimal(token_price) - 1


def liquidate(
    sale_price: Number,
    alpha: Number,
    tokens: Number,
    deductions: Deductions | None = None,
    balances: dict[str, Number] | None = None,
) -> Liquidation:
    """Liquida la venta de un jugador entre los tenedores de tokens.

    El neto (P - D) nunca es negativo: si las deducciones superan el precio, los tokens
    valen 0 y el club absorbe la diferencia.
    """
    p = to_decimal(sale_price)
    a = to_decimal(alpha)
    n = to_decimal(tokens)
    if p < 0:
        raise ValueError("El precio de venta no puede ser negativo")
    if not (0 < a <= 1):
        raise ValueError("alpha debe estar en (0, 1]")
    if n <= 0:
        raise ValueError("La cantidad de tokens debe ser positiva")

    deductions = deductions or Deductions()
    breakdown = deductions.breakdown(p)
    d = sum(breakdown.values(), Decimal(0))
    net = max(p - d, Decimal(0))
    value = round_down(net * a / n, TOKEN_VALUE_QUANTUM)
    to_holders = net * a

    payouts: dict[str, Decimal] = {}
    if balances:
        held = sum((to_decimal(b) for b in balances.values()), Decimal(0))
        if held > n:
            raise ValueError("Los saldos superan la cantidad de tokens emitidos")
        payouts = {inv: round_down(to_decimal(b) * net * a / n) for inv, b in balances.items()}

    return Liquidation(
        sale_price=p,
        deductions=d,
        deductions_breakdown=breakdown,
        net_price=net,
        alpha=a,
        tokens=n,
        value_per_token=value,
        to_token_holders=to_holders,
        to_club=net - to_holders,
        payouts=payouts,
    )
