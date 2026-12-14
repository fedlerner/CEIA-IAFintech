# 2. Modelo económico y simulación

> La implementación está en `src/economics/` y los tests en `tests/economics/`.

## Ciclo de vida del token

1. **Campaña** (`campaign.py`): todo o nada. Si al cierre no se alcanza el monto mínimo se
   devuelven los aportes; si se alcanza, se emiten tokens a precio fijo.
2. **Tenencia**: los tokens pueden negociarse en el mercado secundario (diseño en `docs/03-arquitectura.md`).
3. **Venta y liquidación** (`liquidation.py`): V = (P − D) × α / N. Si la campaña cerró
   entre el mínimo y el objetivo, se usa α efectivo = α × recaudado / objetivo
   (`effective_alpha`) y el resto de α queda para el club.

## Deducciones

Solidaridad FIFA (5 %), parte del jugador por el art. 21bis del RSTP 2027 (5 % si gana menos de
150.000 euros por año), porcentajes de futuras ventas ya cedidos, comisiones y costos fijos.
Ver `docs/01-marco-regulatorio.md`.

## Casos particulares (`scenarios.py`)

| Caso | Tratamiento |
|---|---|
| Jugador libre al terminar el contrato | P = 0, los tokens valen 0 |
| Préstamo con cargo | Se reparte el cargo y el token sigue vigente |
| Lesión grave | P = valor de mercado × (1 − deterioro) |
| Intercambio | P = efectivo + valuación del jugador recibido (modelo de la fase 4) |
| Venta parcial | Se reparte lo vendido y queda α × (1 − fracción) para la próxima venta |

## Protecciones al inversor (`protections.py`)

- Precio mínimo de venta: por debajo, la venta requiere aprobación de más del 50 % de los tokens.
- Obligación de informar ofertas: aceptar menos que la mejor oferta informada también
  requiere aprobación.
- Opción de recompra: el club puede recomprar los tokens al precio de emisión capitalizado
  a una tasa anual pactada.
