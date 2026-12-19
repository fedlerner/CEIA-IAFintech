# Crowdfunding tokenizado para la compra de pases de jugadores

Trabajo de la materia **IA aplicado a FinTech** (CEIA, FIUBA, prof. Dr. Hernán D. Merlino).
Autor: Federico Ezequiel Lerner.

Prueba de concepto de una plataforma en la que un club financia la compra de un jugador
emitiendo tokens; cuando el club vende al jugador, cada tenedor cobra en proporción a sus
tokens. Incluye la simulación del modelo económico, contratos inteligentes desplegados en una
red de prueba con un prototipo web, y un modelo de IA que estima el valor de mercado de los
jugadores.

> **Enfoque académico:** el artículo 18ter del Reglamento sobre el Estatuto y la Transferencia
> de Jugadores de la FIFA prohíbe hoy este esquema en el fútbol federado. El análisis de esa
> restricción y de las alternativas viables está en `docs/01-marco-regulatorio.md` y en
> `docs/06-informe-final.md`.

## Para empezar

| Qué | Dónde |
|---|---|
| Demo web (Base Sepolia) | **<https://crowdfunding-pases.vercel.app>** |
| Informe final | [`docs/06-informe-final.md`](docs/06-informe-final.md) |
| Hoja de ruta acordada | [`Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf`](Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf) |
| Cómo probar la demo | [sección "Probar la demo"](#probar-la-demo) |
| Contratos y transacciones de ejemplo | [sección "La demo en la red de prueba"](#la-demo-en-la-red-de-prueba) |

## Qué contempla el trabajo

El trabajo sigue las seis fases de la hoja de ruta. Cada una tiene su documento en `docs/`.

| Fase | Documento | Qué se hizo | Resultado |
|---|---|---|---|
| 1. Marco regulatorio y estado del arte | [`01-marco-regulatorio.md`](docs/01-marco-regulatorio.md) | Restricciones de FIFA (art. 18ter y 21bis de 2027), CNV (valor negociable, sandbox, PSAV) y UIF; antecedentes (fan tokens, fondos de TPO, AFA y Argentinos Juniors con Win, Fantex) | Matriz de restricciones y alternativas (otros deportes, derechos de formación, bono del club) |
| 2. Modelo económico y simulación | [`02-modelo-economico.md`](docs/02-modelo-economico.md), `src/economics/` | Campaña todo o nada, liquidación, casos particulares (jugador libre, venta con pérdida, cesiones previas) y protecciones al inversor | Simulación en Python con 46 tests |
| 3. Arquitectura y contratos | [`03-arquitectura.md`](docs/03-arquitectura.md), [`docs/adr/`](docs/adr/), `contracts/` | KYC, token por jugador, custodia de la campaña y distribución de la venta, con pausa de emergencia; diseño del mercado secundario y de la billetera ERC-4337 | 4 contratos y la pausa, 60 tests de Foundry, 5 ADR |
| 4. Componentes de IA | [`04-ia.md`](docs/04-ia.md), `src/valuation/`, `notebooks/` | Valuación de jugadores con XGBoost y explicabilidad con SHAP, sobre datos públicos de Transfermarkt más partidos de ligas sudamericanas | MAE −40 % frente a la referencia (−20 % en la liga argentina con partidos locales) |
| 5. Seguridad, riesgos y gobernanza | [`05-riesgos.md`](docs/05-riesgos.md) | Modelo de amenazas, Slither, revisión manual, tres rondas con un segundo modelo (Gemini), Halmos, checklist del comité de riesgos, NIST AI RMF, KYC/PLA | Slither sin hallazgos; sin críticos abiertos; 3 propiedades probadas con ejecución simbólica |
| 6. Integración y entrega | [`06-informe-final.md`](docs/06-informe-final.md) | Despliegue en Base Sepolia, prototipo web, viabilidad en otros deportes, conclusiones y limitaciones | Demo pública con los contratos verificados |

## La demo en la red de prueba

La demo despliega los cuatro contratos, una stablecoin de prueba sin valor (tUSD) y una
"canilla" que reemplaza al KYC: cualquiera se verifica y recibe 10.000 tUSD una vez por cuenta.
El código de los seis contratos está verificado en Basescan, así que se puede leer y llamar desde
el explorador.

| Contrato | Para qué sirve | Dirección (Base Sepolia, chain id 84532) |
|---|---|---|
| `CampaignEscrow` | Custodia de la campaña: aportes, cierre, reclamo de tokens y devoluciones | [`0xA710AEB9B2D239787529e83Ee593EFea08cdcCF4`](https://sepolia.basescan.org/address/0xA710AEB9B2D239787529e83Ee593EFea08cdcCF4) |
| `PlayerToken` | Token del jugador ("Jugador Demo", JDEMO); solo circula entre cuentas verificadas | [`0x0bAEE7a07F364c4067bF87441012de62053D9eBf`](https://sepolia.basescan.org/address/0x0bAEE7a07F364c4067bF87441012de62053D9eBf) |
| `SaleDistributor` | Informe de la venta, depósito y cobro proporcional | [`0xca00159eC21DBc303489BA6769037653F74081ea`](https://sepolia.basescan.org/address/0xca00159eC21DBc303489BA6769037653F74081ea) |
| `KYCRegistry` | Registro de cuentas verificadas | [`0xd116C19bCcB5aA7009E615949369c905A8D6aC42`](https://sepolia.basescan.org/address/0xd116C19bCcB5aA7009E615949369c905A8D6aC42) |
| `TestUSD` | Stablecoin de prueba (6 decimales, como USDC) | [`0x4271960c79120b2286cA9a6438Ffd32D7B93E2d4`](https://sepolia.basescan.org/address/0x4271960c79120b2286cA9a6438Ffd32D7B93E2d4) |
| `DemoFaucet` | Canilla: verifica la cuenta y entrega 10.000 tUSD | [`0xAf92B5579F548e0B42eC60d051fec47A1Cd78fF7`](https://sepolia.basescan.org/address/0xAf92B5579F548e0B42eC60d051fec47A1Cd78fF7) |

La cuenta que desplegó ([`0xfF5aBC1180a0CEEBc4b7f71F85C31AbB3B3007F5`](https://sepolia.basescan.org/address/0xfF5aBC1180a0CEEBc4b7f71F85C31AbB3B3007F5))
es a la vez club, oráculo de la venta y guardián de la pausa. En producción serían multifirmas
distintas (checklist de la sección 5.4).

**Parámetros de la campaña:** objetivo de 100.000 tUSD, mínimo de 30.000, precio de 1 tUSD por
token, α (porcentaje del pase tokenizado) del 50 %. Cierra el **1 de enero de 2027 a las 23:32**
(hora de Argentina), o antes si se llega al objetivo. Si al cierre no se llegó al mínimo, la
campaña falla y cada inversor recupera su aporte completo.

### Ejemplo: un aporte de 1.500 tUSD

El 19 de diciembre de 2026 se probó el flujo del inversor con una cuenta nueva de MetaMask
([`0x9181…dd69`](https://sepolia.basescan.org/address/0x9181960e57fe8770c77E075C683C33019Fe8dd69)):

| Paso | Qué pasó en la cadena | Transacción |
|---|---|---|
| 1. Verificarse | La canilla registró la cuenta en el KYC y le entregó 10.000 tUSD | [`0xda2945d3…0613`](https://sepolia.basescan.org/tx/0xda2945d3493da76a8f1fcacf32f61bdec8e928ffd658cb4028c3ce571bd10613) |
| 2. Permiso | La cuenta autorizó a la custodia a tomar tUSD (`approve`) | [`0xc8e7b975…7a2f`](https://sepolia.basescan.org/tx/0xc8e7b97523db80423b0a3a840b34e88fa624d214fde44b5e57602c883ce47a2f) |
| 3. Aportar | La custodia recibió 1.500 tUSD y registró 1.500 tokens por reclamar (evento `Contributed`) | [`0x381ba5e7…94c4`](https://sepolia.basescan.org/tx/0x381ba5e782007858ba4bd248a5d1a604273c52b44d4d035779d1f63d217494c4) |

Dos detalles de esta prueba:

- MetaMask usó una **cuenta inteligente (EIP-7702)** y mandó las operaciones a través de su
  contrato de delegaciones (`redeemDelegations`). Los contratos funcionaron sin cambios, porque
  no suponen que el inversor sea una cuenta común: es lo que necesita la billetera ERC-4337 del
  diseño (`docs/03-arquitectura.md`, "Billetera del usuario").
- Esa primera versión de la web pedía un permiso ilimitado. Después de la prueba se cambió para
  que pida solo el monto que se aporta (ver la sección 5.8 del documento de riesgos).

## Probar la demo

Hace falta una billetera como [MetaMask](https://metamask.io) y un poco de ETH de prueba de Base
Sepolia para el gas (por ejemplo, del [faucet de Coinbase](https://portal.cdp.coinbase.com/onchain-tools/faucet)).
Conviene usar una cuenta nueva: los fondos no tienen valor.

1. Entrar a <https://crowdfunding-pases.vercel.app> y tocar **Conectar billetera**. Si la
   billetera está en otra red, tocar **Cambiar a Base Sepolia**.
2. **1. Verificarse** → **Verificarme y recibir tUSD**. La cuenta queda con KYC "Verificada" y
   10.000 tUSD.
3. **2. Aportar** → escribir un monto (por ejemplo 1.500) → **Aportar**. La primera vez se firman
   dos transacciones: el permiso y el aporte.
4. Ver el resultado: sube "Recaudado" y la barra, y en "Tu cuenta" aparecen "Aportado" y los
   tokens por reclamar. Al pie de la página están los links a los contratos en Basescan, con las
   transacciones.
5. Para ver el KYC en acción: con una segunda cuenta sin verificar, **Aportar** queda
   deshabilitado; y si se transfieren tokens a una cuenta sin KYC, la transacción revierte.

**Después del cierre (1/1/2027):**

- Si la campaña no llegó al mínimo, cualquiera la cierra con **Cerrar campaña** y cada inversor
  usa **Recuperar mi aporte**.
- Si llegó, alguien la cierra con **Cerrar campaña** (el estado pasa a "Exitosa") y después cada
  inversor usa **Reclamar tokens**. El informe de la venta y el depósito los hace la
  cuenta del club (el panel de roles solo aparece con esa cuenta) y después cada tenedor usa
  **Cobrar**.

La página también tiene un **simulador de liquidación** que no necesita billetera y una tabla
con **valuaciones del modelo de IA** sobre jugadores que el modelo no vio al entrenar.

### Ciclo completo sin esperar al cierre

El ciclo entero (aportes, cierre, reclamo, venta, depósito y cobro) se puede ver de dos formas:

```bash
# 1. Con los tests: el ejemplo base de la hoja de ruta, paso a paso y con cada llamada
cd contracts && forge test --match-test test_ejemploBaseVentaConDistribucionProporcional -vvvv

# 2. Con la web contra una red local (anvil), donde uno es club, oráculo e inversor
#    (instrucciones en web/README.md)
```

## Estructura

```
CEIA-IAFintech/
├── docs/                 # documentos de cada fase, ADR y prompt de auditoría
├── src/economics/        # fase 2: campaña, liquidación, casos particulares y protecciones
├── src/valuation/        # fase 4: datos, variables, modelos, evaluación y SHAP
├── tests/                # tests de Python
├── notebooks/            # fase 4: notebook de valuación
├── contracts/            # fase 3: contratos en Solidity (Foundry), tests y script de despliegue
├── reports/valuacion/    # métricas y gráficos del modelo
├── web/                  # prototipo web (Next.js) de la demo
└── data/raw/             # dataset público (no se versiona)
```

## Cómo correrlo

Requiere Python 3.10 o superior.

### Simulación del modelo económico

```bash
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
pytest tests/economics  # 46 tests
simular-liquidacion     # ejemplo base y casos particulares
```

### Valuación de jugadores

Usa el dataset público [transfermarkt-datasets](https://github.com/dcaribou/transfermarkt-datasets)
(licencia CC0).

```bash
pip install -e ".[dev,ml]"
pytest                  # 59 tests de Python (46 del modelo económico y 13 de la valuación)
mkdir -p data/raw && cd data/raw
for f in players player_valuations appearances competitions; do
  curl -fLO https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/$f.csv.gz
done
cd ../..
entrenar-valuacion      # métricas y gráficos en reports/valuacion/
jupyter notebook notebooks/01-valuacion-jugadores.ipynb
```

Los partidos de las ligas sudamericanas no están en el dataset público. Se descargan con
`python -m valuation.scrape_sudamerica` (uso académico; ver `docs/04-ia.md`). Sin ese archivo,
el entrenamiento funciona igual y marca esas ligas como sin cobertura.

### Contratos

Requiere [Foundry](https://getfoundry.sh).

```bash
git submodule update --init --recursive
cd contracts
forge test              # 60 tests, incluidos los de fuzzing
halmos --match-contract SymbolicTest      # opcional: pip install halmos
slither . --filter-paths "lib/|test/"   # opcional: pip install slither-analyzer
```

### Desplegar la demo

Quien despliega queda como club, oráculo y guardián. Con `--verify`, el código queda verificado
en Basescan (hace falta una clave gratuita de la API de Etherscan, que sirve para Base Sepolia).

```bash
cd contracts
cast wallet import demo --interactive    # una sola vez: guarda la clave cifrada, nunca en el repo
export ETHERSCAN_API_KEY=...             # opcional, para verificar en Basescan
CAMPAIGN_DAYS=14 TARGET_USD=100000 MIN_USD=30000 \
forge script script/DeployDemo.s.sol --rpc-url base_sepolia --account demo --broadcast \
  --verify --etherscan-api-key "$ETHERSCAN_API_KEY"
cd ../web && npm install && npm run sync # copia ABI y direcciones al prototipo
```

El prototipo web está en [`web/`](web/README.md) y se publica en Vercel con `web` como
directorio raíz.

## Calidad y seguridad

La integración continua (`.github/workflows/ci.yml`) corre en cada pull request y en cada push
a `main`:

| Job | Qué verifica |
|---|---|
| `python` | `ruff` y los 59 tests de Python |
| `contracts` | `forge fmt`, compilación y los 60 tests de Foundry (fuzzing con 1.000 corridas) |
| `slither` | Análisis estático de los contratos; falla ante cualquier hallazgo de severidad baja o mayor |
| `halmos` | Tres propiedades probadas con ejecución simbólica (control de acceso, reembolso único y pausa acotada) |
| `web` | Compilación y chequeo de tipos del prototipo, igual que en Vercel |

El detalle de la auditoría, los hallazgos y sus correcciones está en
[`docs/05-riesgos.md`](docs/05-riesgos.md).

## Modelo de liquidación

El valor de cada token al vender al jugador es

    V = (P − D) × α / N

donde P es el precio de venta, D la suma de las deducciones (mecanismo de solidaridad, parte
del jugador del art. 21bis del reglamento de FIFA de 2027, porcentajes de futuras ventas ya
cedidos, comisiones y costos fijos), α el porcentaje del pase tokenizado y N la cantidad de
tokens emitidos. Si la campaña cerró entre el mínimo y el objetivo, α se reduce en proporción a
lo recaudado. Los montos se calculan con `Decimal` en Python y con enteros en Solidity, y se
redondean hacia abajo para que el reparto nunca supere lo distribuible.

## Herramientas de IA utilizadas

| Parte | Herramienta | Uso |
|---|---|---|
| Relevamiento regulatorio y bibliográfico | Claude (Anthropic), NotebookLM (Google), búsqueda web y arXiv | Búsqueda y síntesis de fuentes, todas citadas |
| Simulación, contratos, web y valuación | Claude | Generación de código y tests, con revisión del autor |
| Auditoría de los contratos | Claude y Gemini (Google) | Revisión asistida y tres rondas con un segundo modelo; cada hallazgo se reprodujo con un test |
| Valuación de jugadores | XGBoost y SHAP | Modelo de aprendizaje automático y explicabilidad |
| Documentación | Claude | Borradores revisados y editados por el autor |

El detalle está en la sección 6.5 del informe final.
