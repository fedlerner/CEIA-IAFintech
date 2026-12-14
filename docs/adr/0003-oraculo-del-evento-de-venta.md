# ADR 0003: Oráculo del evento de venta con rol dedicado

**Estado:** aceptada (riesgo abierto)

## Contexto
El precio de venta y las deducciones ocurren fuera de la cadena: los informa el club, que a
su vez es parte interesada.

## Decisión
Un rol `SALE_ORACLE_ROLE` separado del club, pensado para una multifirma con respaldo
documental (contrato de transferencia registrado en FIFA TMS). El oráculo solo informa, una
vez; el depósito de (P − D) × α lo hace el club (o un garante) desde su propia cuenta con
`depositProceeds()`.
(Versión inicial: el contrato cobraba al club con `transferFrom`; se cambió en la fase 5,
hallazgo H-01.)

## Consecuencias
- Sigue siendo un punto de confianza centralizado: si el oráculo informa un precio menor,
  los inversores cobran menos. Se analiza en la fase 5 junto con las protecciones de la
  fase 2 (precio mínimo y ofertas informadas).
- Si el club no deposita, los inversores no pueden retirar: es un riesgo de contraparte que
  se cubre fuera de la cadena (contrato con el club, garantía) y se documenta en la fase 5.
