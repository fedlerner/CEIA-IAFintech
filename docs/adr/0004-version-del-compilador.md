# ADR 0004: Solidity 0.8.39

**Estado:** aceptada (fase 5)

## Contexto
El material de la cursada sobre auditoría señala el aviso SOL-2026-7 (Yul Optimizer
Knowledge Base Stale Bookkeeping), que afecta la generación optimizada vía IR y se corrige
en solc 0.8.38. Los contratos se escribieron con 0.8.28.

## Decisión
Fijar `solc_version = "0.8.39"` y `pragma solidity ^0.8.39`. No se usa `via_ir` ni
ensamblador en línea.

## Consecuencias
- Se descarta el compilador afectado por el defecto conocido.
- Los 29 tests que había en ese momento y Slither dan el mismo resultado con 0.8.39.
