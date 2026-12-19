"""Mecanismos de protección del inversor ante conflictos de interés del club (fase 2, punto 4).

- Precio mínimo de venta: una venta por debajo requiere aprobación de los tenedores.
- Opción de recompra: el club puede recomprar los tokens pagando un precio piso.
- Obligación de informar ofertas: el club no puede aceptar una oferta menor a la mejor
  informada sin justificarlo.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date
from decimal import Decimal

from economics.money import Number, to_decimal


@dataclass(frozen=True)
class Offer:
    bidder: str
    amount: Decimal
    received_on: date


@dataclass
class InvestorProtections:
    token_price: Number
    min_sale_price: Number
    buyback_annual_rate: Number = Decimal("0.08")
    approval_quorum: Number = Decimal("0.5")
    offers: list[Offer] = field(default_factory=list)

    def __post_init__(self) -> None:
        self.token_price = to_decimal(self.token_price)
        self.min_sale_price = to_decimal(self.min_sale_price)
        self.buyback_annual_rate = to_decimal(self.buyback_annual_rate)
        self.approval_quorum = to_decimal(self.approval_quorum)
        if self.token_price <= 0:
            raise ValueError("El precio del token debe ser positivo")
        if self.min_sale_price < 0:
            raise ValueError("El precio mínimo de venta no puede ser negativo")
        if self.buyback_annual_rate < 0:
            raise ValueError("La tasa de recompra no puede ser negativa")
        if not (0 <= self.approval_quorum < 1):
            raise ValueError("El quórum debe estar en [0, 1): se aprueba con más que esa fracción")

    def disclose_offer(self, bidder: str, amount: Number, received_on: date) -> Offer:
        offer = Offer(bidder, to_decimal(amount), received_on)
        if offer.amount <= 0:
            raise ValueError("La oferta debe ser positiva")
        self.offers.append(offer)
        return offer

    @property
    def best_offer(self) -> Offer | None:
        return max(self.offers, key=lambda o: o.amount, default=None)

    def sale_requires_approval(self, sale_price: Number) -> bool:
        """Una venta requiere aprobación si está bajo el piso o bajo la mejor oferta informada."""
        p = to_decimal(sale_price)
        best = self.best_offer
        return p < self.min_sale_price or (best is not None and p < best.amount)

    def sale_approved(self, sale_price: Number, votes_for: Number, tokens: Number) -> bool:
        """Aprueba la venta si no requiere votación o si se alcanza el quórum de tokens."""
        if not self.sale_requires_approval(sale_price):
            return True
        votes, total = to_decimal(votes_for), to_decimal(tokens)
        if total <= 0:
            raise ValueError("La cantidad de tokens debe ser positiva")
        if not (0 <= votes <= total):
            raise ValueError("Los votos a favor deben estar entre 0 y la cantidad de tokens")
        return votes / total > self.approval_quorum

    def buyback_price(self, years_held: Number) -> Decimal:
        """Precio de recompra por token: el de emisión capitalizado a la tasa anual pactada."""
        y = to_decimal(years_held)
        if y < 0:
            raise ValueError("Los años de tenencia no pueden ser negativos")
        return self.token_price * (1 + self.buyback_annual_rate) ** int(y) * (
            1 + self.buyback_annual_rate * (y - int(y))
        )
