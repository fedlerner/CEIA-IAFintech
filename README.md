# Crowdfunding tokenizado para la compra de pases de jugadores

Trabajo de la materia **IA aplicado a FinTech** (CEIA, FIUBA, prof. Dr. Hernán D. Merlino).
Autor: Federico Ezequiel Lerner.

Prueba de concepto de una plataforma en la que un club financia la compra de un jugador
emitiendo tokens; cuando el club vende al jugador, cada tenedor cobra en proporción a sus
tokens. Incluye la simulación del modelo económico, contratos inteligentes mínimos y un modelo
de IA que estima el valor de mercado de los jugadores.

> **Enfoque académico:** el artículo 18ter del Reglamento sobre el Estatuto y la Transferencia
> de Jugadores de la FIFA prohíbe hoy este esquema en el fútbol federado. El análisis de esa
> restricción y de las alternativas viables está en `docs/01-marco-regulatorio.md` y en
> `docs/06-informe-final.md`.

La **demo** está publicada en <https://crowdfunding-pases.vercel.app> (red de prueba Base
Sepolia, con una billetera como MetaMask).

El **informe final** está en [`docs/06-informe-final.md`](docs/06-informe-final.md) y la hoja de
ruta en [`Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf`](Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf).

## Documentos

| Fase | Documento | Resultado |
|---|---|---|
| 1. Marco regulatorio y estado del arte | [`docs/01-marco-regulatorio.md`](docs/01-marco-regulatorio.md) | Matriz de restricciones (FIFA, CNV, UIF) y alternativas |
| 2. Modelo económico y simulación | [`docs/02-modelo-economico.md`](docs/02-modelo-economico.md) | Simulación con 37 tests |
| 3. Arquitectura y contratos inteligentes | [`docs/03-arquitectura.md`](docs/03-arquitectura.md), [`docs/adr/`](docs/adr/) | 4 contratos y una pausa de emergencia, 60 tests, Halmos, 5 ADR |
| 4. Componentes de IA | [`docs/04-ia.md`](docs/04-ia.md) | XGBoost: MAE −40 % frente a la referencia (−20 % en la liga argentina con partidos locales) |
| 5. Seguridad, riesgos y gobernanza | [`docs/05-riesgos.md`](docs/05-riesgos.md) | Slither sin hallazgos; auditoría sin críticos abiertos |
| 6. Integración y entrega | [`docs/06-informe-final.md`](docs/06-informe-final.md) | Informe final |

## Estructura

```
CEIA-IAFintech/
├── docs/                 # documentos de cada fase, ADR y prompt de auditoría
├── src/economics/        # fase 2: campaña, liquidación, casos particulares y protecciones
├── src/valuation/        # fase 4: datos, variables, modelos, evaluación y SHAP
├── tests/                # tests de Python
├── notebooks/            # fase 4: notebook de valuación
├── contracts/            # fase 3: contratos en Solidity (Foundry) y sus tests
├── reports/valuacion/    # métricas y gráficos del modelo
├── web/                  # prototipo web (Next.js) para la demo en testnet
└── data/raw/             # dataset público (no se versiona)
```

## Cómo correrlo

Requiere Python 3.10 o superior.

### Simulación del modelo económico

```bash
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
pytest                  # tests de Python
simular-liquidacion     # ejemplo base y casos particulares
```

### Valuación de jugadores

Usa el dataset público [transfermarkt-datasets](https://github.com/dcaribou/transfermarkt-datasets)
(licencia CC0).

```bash
pip install -e ".[dev,ml]"
mkdir -p data/raw && cd data/raw
for f in players player_valuations appearances competitions; do
  curl -fLO https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/$f.csv.gz
done
cd ../..
entrenar-valuacion      # métricas y gráficos en reports/valuacion/
jupyter notebook notebooks/01-valuacion-jugadores.ipynb
```

### Contratos

Requiere [Foundry](https://getfoundry.sh).

```bash
git submodule update --init --recursive
cd contracts
forge test              # 60 tests, incluidos los de fuzzing
halmos --match-contract SymbolicTest      # opcional: pip install halmos
slither . --filter-paths "lib/|test/"   # opcional: pip install slither-analyzer
```

La integración continua (`.github/workflows/ci.yml`) corre `ruff`, `pytest`, `forge fmt`,
`forge test`, Slither, Halmos y la compilación del prototipo web en cada pull request.

### Demo en la red de prueba

La demo despliega los cuatro contratos, una stablecoin de prueba (tUSD) y una canilla que
verifica el KYC y entrega tUSD a quien la usa. Quien despliega queda como club, oráculo y
guardián de la pausa de emergencia. Con `--verify`, el código fuente queda verificado en
Basescan (hace falta una clave gratuita de la API de Etherscan, que sirve para Base Sepolia).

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
directorio raíz: **<https://crowdfunding-pases.vercel.app>**.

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
| Simulación, contratos y valuación | Claude | Generación de código y tests, con revisión del autor |
| Auditoría de los contratos | Claude y Gemini (Google) | Revisión asistida y tres rondas con un segundo modelo; cada hallazgo se reprodujo con un test |
| Valuación de jugadores | XGBoost y SHAP | Modelo de aprendizaje automático y explicabilidad |
| Documentación | Claude | Borradores revisados y editados por el autor |

El detalle está en la sección 6.5 del informe final.
