# ADR 0003: Oráculo del evento de venta con rol dedicado

**Estado:** aceptada (riesgo abierto)

## Contexto
El precio de venta y las deducciones ocurren fuera de la cadena: los informa el club, que a
su vez es parte interesada.

## Decisión
Un rol `SALE_ORACLE_ROLE` separado del club, pensado para una multifirma con respaldo
documental (contrato de transferencia registrado en FIFA TMS). El contrato solo puede cobrar
al club (P − D) × α sobre lo que informa el oráculo, y solo una vez.

## Consecuencias
- Sigue siendo un punto de confianza centralizado: si el oráculo informa un precio menor,
  los inversores cobran menos. Se analiza en la fase 5 junto con las protecciones de la
  fase 2 (precio mínimo y ofertas informadas).
- El club tiene que aprobar el monto antes del informe; si no, el informe revierte.
