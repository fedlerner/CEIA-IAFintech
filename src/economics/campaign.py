"""Ciclo de vida de la campaña de financiamiento (todo o nada).

Si al cierre no se alcanza el monto mínimo, se devuelven todos los aportes. Si se alcanza,
se emiten tokens a precio fijo en proporción a cada aporte.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal
from enum import Enum

from economics.money import Number, to_decimal


class CampaignStatus(str, Enum):
    OPEN = "abierta"
    SUCCEEDED = "exitosa"
    FAILED = "fallida"


@dataclass
class CampaignResult:
    status: CampaignStatus
    raised: Decimal
    tokens_issued: Decimal
    balances: dict[str, Decimal]
    refunds: dict[str, Decimal]


@dataclass
class Campaign:
    """Campaña para financiar el porcentaje tokenizado del pase de un jugador.

    target: monto que se busca recaudar (alpha * precio de compra del pase).
    min_raise: monto mínimo para que la campaña se considere exitosa.
    token_price: precio de emisión de cada token.
    """

    target: Number
    min_raise: Number
    token_price: Number = 1
    contributions: dict[str, Decimal] = field(default_factory=dict)
    status: CampaignStatus = CampaignStatus.OPEN

    def __post_init__(self) -> None:
        self.target = to_decimal(self.target)
        self.min_raise = to_decimal(self.min_raise)
        self.token_price = to_decimal(self.token_price)
        if self.token_price <= 0:
            raise ValueError("El precio del token debe ser positivo")
        if not (0 < self.min_raise <= self.target):
            raise ValueError("El mínimo debe ser positivo y no superar al objetivo")

    @property
    def raised(self) -> Decimal:
        return sum(self.contributions.values(), Decimal(0))

    def contribute(self, investor: str, amount: Number) -> Decimal:
        """Registra un aporte. Si supera lo que falta para el objetivo, acepta solo el resto."""
        if self.status is not CampaignStatus.OPEN:
            raise RuntimeError("La campaña ya está cerrada")
        amount = to_decimal(amount)
        if amount <= 0:
            raise ValueError("El aporte debe ser positivo")
        accepted = min(amount, self.target - self.raised)
        if accepted <= 0:
            raise RuntimeError("La campaña ya alcanzó el objetivo")
        self.contributions[investor] = self.contributions.get(investor, Decimal(0)) + accepted
        return accepted

    def close(self) -> CampaignResult:
        """Cierra la campaña: emite tokens si se alcanzó el mínimo, o devuelve los aportes."""
        if self.status is not CampaignStatus.OPEN:
            raise RuntimeError("La campaña ya está cerrada")
        if self.raised >= self.min_raise:
            self.status = CampaignStatus.SUCCEEDED
            balances = {inv: amt / self.token_price for inv, amt in self.contributions.items()}
            return CampaignResult(
                status=self.status,
                raised=self.raised,
                tokens_issued=sum(balances.values(), Decimal(0)),
                balances=balances,
                refunds={},
            )
        self.status = CampaignStatus.FAILED
        return CampaignResult(
            status=self.status,
            raised=self.raised,
            tokens_issued=Decimal(0),
            balances={},
            refunds=dict(self.contributions),
        )
