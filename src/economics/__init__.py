"""Modelo económico del crowdfunding tokenizado de pases de jugadores (fase 2).

El valor de liquidación de cada token es V = (P - D) * alpha / N, donde P es el precio de
venta, D la suma de las deducciones, alpha el porcentaje del pase tokenizado y N la
cantidad de tokens emitidos.
"""

from economics.campaign import Campaign, CampaignResult, CampaignStatus
from economics.liquidation import Deductions, Liquidation, effective_alpha, liquidate
from economics.protections import InvestorProtections, Offer

__all__ = [
    "Campaign",
    "CampaignResult",
    "CampaignStatus",
    "Deductions",
    "InvestorProtections",
    "Liquidation",
    "Offer",
    "effective_alpha",
    "liquidate",
]
