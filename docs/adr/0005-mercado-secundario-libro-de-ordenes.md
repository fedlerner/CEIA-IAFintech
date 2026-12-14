# ADR 0005: Mercado secundario con libro de órdenes operado por un PSAV

## Contexto
Los tokens de cada jugador tienen pocos tenedores y poco volumen. La hoja de ruta plantea dos
opciones: un libro de órdenes o un creador de mercado automatizado (AMM). La RG CNV 1058
exige que la intermediación de activos virtuales pase por un PSAV registrado.

## Decisión
Libro de órdenes fuera de la cadena, operado por un PSAV, con liquidación atómica en la cadena
entre cuentas verificadas, banda de precio justo y cortes automáticos.

## Consecuencias
- No hace falta aportar liquidez a un pool ni asumir pérdida impermanente.
- Mover el precio exige contrapartes reales, lo que encarece la manipulación y elimina el
  ataque con préstamos flash sobre un pool.
- El PSAV es un punto centralizado: puede demorar o censurar órdenes. Se mitiga con la
  liquidación en la cadena (el PSAV no custodia los tokens) y con la supervisión de la CNV.
- La liquidez puede ser baja; un AMM queda como alternativa para cuando exista volumen.
