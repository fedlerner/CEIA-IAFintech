# Contratos (fase 3)

Contratos mínimos en Solidity 0.8.39 con OpenZeppelin 5.4 y Foundry. Ver
[`docs/03-arquitectura.md`](../docs/03-arquitectura.md).

```bash
git submodule update --init --recursive   # forge-std y OpenZeppelin
cd contracts
forge build
forge test        # 60 tests, incluye fuzzing
halmos --match-contract SymbolicTest   # ejecución simbólica (pip install halmos)
slither . --filter-paths "lib/|test/"
forge fmt --check
```
