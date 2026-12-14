"""Utilidades para trabajar con montos en Decimal y evitar errores de punto flotante."""

from decimal import ROUND_DOWN, Decimal

Number = int | float | str | Decimal

CENT = Decimal("0.01")
TOKEN_VALUE_QUANTUM = Decimal("0.000001")


def to_decimal(value: Number) -> Decimal:
    """Convierte un número a Decimal pasando por str para no arrastrar error binario."""
    if isinstance(value, Decimal):
        return value
    return Decimal(str(value))


def round_down(value: Decimal, quantum: Decimal = CENT) -> Decimal:
    """Redondea hacia abajo: el contrato nunca puede pagar más de lo que tiene."""
    return value.quantize(quantum, rounding=ROUND_DOWN)
