# ADR 0002: Distribución por retiro (pull) y congelamiento del token

**Estado:** aceptada

## Contexto
Al vender al jugador hay que repartir el producido entre todos los tenedores. Recorrer la
lista de tenedores en una sola transacción no escala y expone a fallas por gas o por un
destinatario que rechaza el pago.

## Decisión
- `reportSale` fija el monto para tenedores y la oferta de tokens en ese momento, y
  congela el token (solo se puede quemar).
- Cada inversor llama a `redeem()`, que quema su saldo y le paga
  saldo × monto / oferta, redondeando hacia abajo.

## Consecuencias
- Costo constante por inversor y sin riesgo de que un tenedor bloquee al resto.
- Con el token congelado, la oferta no cambia después de la venta y el reparto es exacto.
- El redondeo hacia abajo deja como mucho una unidad mínima de stablecoin por inversor en
  el contrato (verificado con fuzzing).
