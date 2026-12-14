# Crowdfunding tokenizado para la compra de pases de jugadores

Trabajo de la materia **IA aplicado a FinTech** (CEIA, FIUBA). Prueba de concepto de una
plataforma en la que un club financia la compra de un jugador emitiendo tokens; cuando el
club vende al jugador, cada tenedor cobra en proporción a sus tokens.

La hoja de ruta completa está en
[`Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf`](Hoja_de_Ruta-CrowdFunding_tokenizado_jugadores.pdf).

> Enfoque académico: el artículo 18ter del Reglamento sobre el Estatuto y la Transferencia
> de Jugadores de la FIFA prohíbe hoy este esquema en el fútbol federado.

## Estructura

```
CEIA-IAFintech/
├── docs/                 # documentos de cada fase y decisiones de arquitectura (adr/)
├── src/economics/        # fase 2: campaña, liquidación, casos particulares y protecciones
├── tests/                # tests de la simulación
├── contracts/            # fase 3: KYC, token, custodia y distribución en Solidity (Foundry)
├── src/valuation/        # fase 4: valuación de jugadores con XGBoost
├── notebooks/            # fase 4: notebook de valuación
├── reports/valuacion/    # métricas y gráficos del modelo
└── data/                 # datasets públicos o sintéticos
```

## Estado

| Fase | Estado |
|---|---|
| 1. Marco regulatorio y estado del arte | Hecho: `docs/01-marco-regulatorio.md` |
| 2. Modelo económico y simulación | Simulación y tests listos |
| 3. Arquitectura y contratos inteligentes | Contratos y tests listos |
| 4. Componentes de IA | Valuación implementada y evaluada |
| 5. Seguridad, riesgos y gobernanza | Auditoría con Slither y dos revisiones (Claude y Gemini) |
| 6. Integración y entrega | Pendiente |

## Cómo correrlo

Requiere Python 3.10 o superior.

```bash
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
pytest                  # tests de la simulación
simular-liquidacion     # ejemplo base y casos particulares
```

Valuación de jugadores (fase 4):

```bash
pip install -e ".[dev,ml]"
mkdir -p data/raw && cd data/raw
for f in players player_valuations appearances competitions; do
  curl -fLO https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/$f.csv.gz
done
cd ../..
entrenar-valuacion      # métricas y gráficos en reports/valuacion/
```

Contratos (requiere [Foundry](https://getfoundry.sh)):

```bash
git submodule update --init --recursive
cd contracts && forge test
```

## Modelo de liquidación

El valor de cada token al vender al jugador es

    V = (P − D) × α / N

donde P es el precio de venta, D la suma de las deducciones (mecanismo de solidaridad,
porcentajes de futuras ventas ya cedidos, comisiones y costos fijos), α el porcentaje del
pase tokenizado y N la cantidad de tokens emitidos. Los montos se calculan con `Decimal`
y se redondean hacia abajo, para que el reparto nunca supere lo distribuible.

## Herramientas de IA utilizadas

El código se desarrolla con asistencia de Claude (Anthropic), con revisión propia de cada
cambio. El detalle por componente se completa en la fase 6.
