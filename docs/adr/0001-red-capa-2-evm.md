# ADR 0001: Red de capa 2 compatible con EVM

**Estado:** propuesta

## Contexto
La plataforma necesita muchas operaciones chicas (aportes, transferencias en el mercado
secundario, retiros) y los inversores son minoristas, así que el costo por operación importa.

## Decisión
Diseñar para una red de capa 2 compatible con EVM (por ejemplo, un rollup como Arbitrum,
Base u Optimism). Los contratos son Solidity estándar y no dependen de ninguna red en particular.

## Consecuencias
- Costo de gas mucho menor que en la red principal de Ethereum.
- Se hereda la seguridad de Ethereum, con los supuestos propios del rollup (secuenciador
  centralizado, ventana de retiro en los optimistas).
- La prueba de concepto se prueba en forma local con Foundry, sin desplegar.
