# Prototipo web

Página en Next.js para probar la plataforma en la red de prueba Base Sepolia, publicada en
<https://crowdfunding-pases.vercel.app>. Incluye:

- la campaña en la cadena (verificarse, aportar, cerrar, reclamar tokens, transferir, cobrar)
  y un panel para la cuenta del club y del oráculo;
- un simulador de liquidación que no necesita billetera;
- valuaciones de ejemplo del modelo XGBoost (`public/valuaciones.json`, generado con
  `python -m valuation.export_demo`).

## Correrlo

```bash
cd web
npm install
npm run dev          # http://localhost:3000, apunta a Base Sepolia
```

Para probar contra una red local:

```bash
anvil                                              # en otra terminal
cd contracts && forge script script/DeployDemo.s.sol --rpc-url http://127.0.0.1:8545 \
  --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 --broadcast
cd ../web && LOCAL=1 npm run sync && NEXT_PUBLIC_CHAIN=local npm run dev
```

(La clave es la primera cuenta pública de prueba de anvil; no tiene fondos reales.)

`npm run sync` copia las ABI de `contracts/out/` y las direcciones de `contracts/deployments/`
a `src/lib/generated.ts`. Hay que correrlo después de cada despliegue y commitear el resultado.
