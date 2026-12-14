"""Simulación por línea de comandos del ejemplo base y de los casos particulares.

Uso: python -m economics.simulate
"""

from __future__ import annotations

from economics.campaign import Campaign
from economics.liquidation import Deductions, Liquidation, liquidate
from economics.scenarios import free_agent, injury_sale, loan, partial_sale, swap

TOKENS = 1_000_000
TOKEN_PRICE = 1
ALPHA = 1


def _row(name: str, liq: Liquidation) -> str:
    ret = liq.return_on(TOKEN_PRICE)
    return (
        f"{name:<38} P = {liq.sale_price:>13,.2f}  D = {liq.deductions:>11,.2f}  "
        f"V = {liq.value_per_token:>9.4f}  rend. = {ret:>+8.2%}"
    )


def main() -> None:
    campaign = Campaign(target=1_000_000, min_raise=800_000, token_price=TOKEN_PRICE)
    campaign.contribute("inversor_a", 100)
    campaign.contribute("resto", 999_900)
    result = campaign.close()
    print(f"Campaña {result.status.value}: {result.raised:,.2f} recaudados, "
          f"{result.tokens_issued:,.0f} tokens emitidos\n")

    base = liquidate(2_000_000, ALPHA, TOKENS, Deductions.none(), balances=result.balances)
    print(_row("Ejemplo base (sin deducciones)", base))
    print(f"{'':<38} el inversor con 100 tokens cobra US$ {base.payouts['inversor_a']}\n")

    print(_row("Venta con solidaridad y comisión 3 %",
               liquidate(2_000_000, ALPHA, TOKENS, Deductions(commission_rate="0.03"))))
    print(_row("Venta por debajo del aporte", liquidate(700_000, ALPHA, TOKENS)))
    print(_row("Jugador libre", free_agent(ALPHA, TOKENS)))
    print(_row("Préstamo (cobro parcial, sigue vigente)", loan(150_000, ALPHA, TOKENS)))
    print(_row("Lesión grave (-40 %) y venta", injury_sale(2_000_000, "0.4", ALPHA, TOKENS)))
    print(_row("Intercambio: 500.000 + jugador 1,2 M", swap(500_000, 1_200_000, ALPHA, TOKENS)))
    ps = partial_sale(1_000_000, "0.5", ALPHA, TOKENS)
    print(_row("Venta parcial 50 % (cobro parcial)", ps.liquidation))
    print(f"{'':<38} alpha remanente para la próxima venta: {ps.remaining_alpha}")


if __name__ == "__main__":
    main()
