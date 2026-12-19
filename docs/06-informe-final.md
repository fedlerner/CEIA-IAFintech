# 6. Informe final

**Crowdfunding tokenizado para la compra de pases de jugadores**
Federico Ezequiel Lerner. IA aplicado a FinTech, CEIA, FIUBA. Profesor: Dr. Hernán D. Merlino.

## 6.1 Resumen

El trabajo diseña una plataforma en la que un club financia la compra de un jugador con un
crowdfunding tokenizado. Cada inversor recibe tokens en proporción a su aporte y, cuando el club
vende al jugador, cobra según el precio de esa venta. Mientras tanto, los tokens se negocian en
un mercado secundario.

La prueba de concepto tiene tres partes implementadas y probadas:

- **Simulación del modelo económico** en Python: campaña, liquidación, casos particulares y
  protecciones al inversor (46 tests).
- **Contratos inteligentes** en Solidity: KYC, token por jugador, custodia de la campaña y
  distribución de la venta, con una pausa de emergencia acotada (60 tests de Foundry, propiedades
  verificadas con ejecución simbólica en Halmos, Slither sin hallazgos y tres rondas de revisión
  con un segundo modelo de lenguaje). Una versión está desplegada en la red de prueba Base
  Sepolia con un prototipo web: <https://crowdfunding-pases.vercel.app>.
- **Valuación de jugadores con XGBoost:** baja el error absoluto medio un 40 % respecto de un
  modelo de referencia, con explicabilidad por SHAP.

El artículo 18ter del reglamento de transferencias de la FIFA prohíbe hoy este esquema en el
fútbol federado. El trabajo tiene un enfoque académico: la restricción forma parte del análisis
y la sección 6.4 evalúa dónde sí podría aplicarse.

## 6.2 Funcionamiento de la plataforma

```mermaid
flowchart TB
    subgraph OFF["Fuera de la cadena"]
        KYCOP[Operador de KYC / PSAV]
        VAL[Valuación con XGBoost]
        SENT[Señal de sentimiento]
        ORREF[Oráculo de precio de referencia]
        LIBRO[Libro de órdenes del PSAV]
        VIG[Detección de manipulación]
        MULTI[Oráculo del evento de venta<br/>multifirma]
    end
    subgraph ON["En la cadena"]
        KYC[KYCRegistry]
        ESC[CampaignEscrow]
        TOK[PlayerToken]
        LIQ[Contrato de liquidación del mercado]
        DIS[SaleDistributor]
    end
    KYCOP --> KYC
    VAL --> ORREF
    SENT --> ORREF
    ORREF -- banda de precio justo --> LIBRO
    LIBRO --> LIQ --> TOK
    LIQ --> VIG
    ESC -- emite --> TOK
    MULTI -- P y D --> DIS
    DIS -- congela y quema --> TOK
```

| Etapa | Qué pasa | Componente | Estado |
|---|---|---|---|
| 1. Verificación | El PSAV verifica la identidad del inversor y registra su cuenta | `KYCRegistry`, billetera ERC-4337 | Implementado (KYC) y diseño (billetera) |
| 2. Campaña | Los inversores aportan stablecoin hasta el plazo o el objetivo. Si no se llega al mínimo, se devuelve todo | `CampaignEscrow`, `economics.campaign` | Implementado |
| 3. Emisión | El club retira lo recaudado y cada inversor reclama sus tokens | `CampaignEscrow`, `PlayerToken` | Implementado |
| 4. Tenencia | Los tokens se negocian entre cuentas verificadas, con banda de precio justo y cortes automáticos | Libro de órdenes, oráculo de referencia, vigilancia | Diseño |
| 5. Referencia de valor | La valuación estima el valor de mercado del jugador; la IA solo sugiere | `valuation` | Implementado |
| 6. Venta | El oráculo informa P y D; el token se congela | `SaleDistributor.reportSale` | Implementado |
| 7. Liquidación | El club deposita (P − D) × α efectivo y cada tenedor retira su parte | `SaleDistributor`, `economics.liquidation` | Implementado |

**Separación entre la IA y la liquidación.** La valuación, el sentimiento y la vigilancia
informan a personas y al mercado, pero nunca mueven fondos. El monto de la liquidación sale solo
del precio real de venta y de una fórmula determinista, la misma en Python y en Solidity:

    V = (P − D) × α × recaudado / objetivo / N

## 6.3 Resultados por fase

| Fase | Entregable | Resultado |
|---|---|---|
| 1. Marco regulatorio | [`01-marco-regulatorio.md`](01-marco-regulatorio.md) | Matriz de restricciones (FIFA, CNV, UIF). Se suma la deducción del art. 21bis del reglamento de FIFA de 2027. |
| 2. Modelo económico | [`02-modelo-economico.md`](02-modelo-economico.md), `src/economics/` | La simulación reproduce el ejemplo base (US$ 1 → US$ 2 por token) y los cinco casos particulares. |
| 3. Contratos | [`03-arquitectura.md`](03-arquitectura.md), `contracts/`, `adr/` | Tests de los tres casos del hito: campaña fallida, campaña exitosa y venta con distribución proporcional. Cinco ADR. |
| 4. IA | [`04-ia.md`](04-ia.md), `notebooks/` | MAE de 1,98 M de euros contra 3,32 M de la referencia (−40 %). Con partidos de ligas sudamericanas descargados de Transfermarkt, el error en la liga argentina baja un 20 %. Con valor previo, 578 mil contra 686 mil de persistencia (−16 %). |
| 5. Riesgos | [`05-riesgos.md`](05-riesgos.md) | Sin hallazgos críticos abiertos. Slither: de 6 hallazgos a 0. Revisión manual: H-01 a H-03 corregidos. Gemini: 10 hallazgos y 3 regresiones, todos reproducidos con un test antes de corregirlos. Después, pausa de emergencia y propiedades probadas con Halmos (5.2.3 y 5.7). |
| Demo | `contracts/script/DeployDemo.s.sol`, `web/` | Despliegue en Base Sepolia, con el código verificado en Basescan y Sourcify (direcciones en `contracts/deployments/84532.json`). Los seis contratos y la configuración de roles usaron 5,58 M de gas y costaron 0,000028 ETH de prueba. La campaña de la demo tiene un objetivo de 100.000 tUSD, un mínimo de 30.000 y cierra el 1 de enero de 2027 a las 23:32 (hora de Argentina). |

Lo que más aportó la revisión con un segundo modelo fueron dos errores de **diseño económico**
que ni el análisis estático ni la primera revisión encontraron: los inversores cobraban todo α
aunque la campaña hubiera juntado solo el mínimo (G-M4), y una campaña podía quedar trabada si la
stablecoin bloqueaba la cuenta del club (G-M1). Para el auditor, el análisis estático y el
modelo de lenguaje se complementan; ninguno reemplaza a los tests.

## 6.4 Viabilidad en otros deportes y con activos alternativos

La pregunta es qué hay que cambiar para que el esquema sea legal sin perder lo que lo hace
interesante: financiamiento colectivo, liquidez en un mercado secundario y pago automático.

| Alternativa | Qué recibe el inversor | Encuadre | Cambios en el diseño | Viabilidad |
|---|---|---|---|---|
| **Fideicomiso financiero tokenizado** | Certificados de participación en un fideicomiso que tiene los derechos de cobro | RG CNV 1069 (sandbox) y PSAV | El club pasa a ser fiduciante y un fiduciario administra. Los contratos no cambian: el fiduciario ocupa el rol del club. | Alta como vehículo legal, pero **no resuelve el art. 18ter** si el activo sigue siendo la venta del jugador. Es la forma, no el fondo. |
| **Deuda del club respaldada por ingresos** (bono deportivo) | Intereses y devolución del capital, con un adicional opcional atado a resultados deportivos o a ventas totales del club | Obligación negociable tokenizada (CNV) | `SaleDistributor` pasa a pagar cupones periódicos en lugar de un pago único. El riesgo es crediticio (el club) y no el valor de un jugador. | Alta. Es lo que terminó haciendo Argentinos Juniors en 2026. El inversor pierde la exposición directa al jugador. |
| **Derechos de formación y mecanismo de solidaridad** | Parte de lo que el club formador cobra cada vez que el jugador es transferido | El derecho es del club por reglamento FIFA; ya hay un caso (Win y la AFA) | Hay **varios eventos de cobro** a lo largo de la carrera: `reportSale` deja de congelar el token y se repite por cada transferencia. La valuación de la fase 4 sirve para estimar el flujo esperado. | Alta. Es la variante más cercana al modelo original que hoy encaja con FIFA. |
| **Otros deportes de equipo** (básquet, vóley, rugby, hockey) | Lo mismo que en el modelo original | Depende del reglamento de cada federación | Ninguno en los contratos. Cambian las deducciones y el dataset de valuación. | A confirmar: no se encontró una prohibición equivalente al 18ter, pero falta revisar cada reglamento. Los montos de transferencia son mucho menores que en el fútbol. |
| **Deportistas individuales** (tenis, golf, boxeo, deportes electrónicos) | Parte de los ingresos futuros del deportista (premios, contratos) | Valor negociable ante la CNV; antecedente: Fantex en EE. UU. | El pago único pasa a un flujo de ingresos. Aparece un conflicto de interés directo con el deportista. | Media. Fantex se discontinuó por baja liquidez. |

**Conclusión de la sección:** la tecnología (contratos, KYC, liquidación determinista, IA para
referencia de valor) se traslada casi sin cambios. Lo que define si es legal es **qué derecho se
tokeniza**. Las dos variantes más viables son tokenizar los derechos de formación del club, que
conserva la exposición al valor del jugador, o emitir deuda del club, que la cambia por riesgo
crediticio. En ambos casos, un fideicomiso financiero bajo el régimen de la CNV es el vehículo
natural.

## 6.5 Herramientas de IA utilizadas

| Parte | Herramienta | Uso | Control humano |
|---|---|---|---|
| Relevamiento regulatorio y bibliográfico | Claude (Anthropic), NotebookLM (Google), búsqueda web y arXiv | Búsqueda y síntesis de normas, casos y publicaciones | Cada afirmación lleva su fuente; lo que no se pudo verificar se marca como tal |
| Simulación económica (Python) | Claude | Generación del código y de los tests | Revisión del autor; tests y `ruff` en CI |
| Contratos (Solidity) | Claude | Generación de los contratos y de los tests de Foundry | Revisión del autor; tests, fuzzing y Slither en CI |
| Auditoría | Claude y Gemini (Google) | Revisión manual asistida y tres rondas de revisión con un segundo modelo | Cada hallazgo se reprodujo con un test antes de corregirlo; los que no aplicaban se justificaron |
| Valuación de jugadores | XGBoost y SHAP (aprendizaje automático, no generativo); Claude para el código | Modelo de valuación y explicabilidad | Separación temporal sin fuga de información y comparación contra referencias |
| Documentación | Claude | Redacción de los borradores | Revisión y edición del autor |

## 6.6 Conclusiones

1. El modelo económico es simple de formalizar, pero tiene casos que cambian el resultado: el
   jugador que queda libre, las ventas parciales, los intercambios y sobre todo las campañas que
   no llegan al objetivo. Implementar la misma fórmula en Python y en Solidity permitió
   contrastar una contra la otra.
2. Los contratos mínimos alcanzan para el ciclo completo (campaña, emisión, venta y
   liquidación) con cuatro contratos chicos. La seguridad no vino del tamaño, sino de los tests que
   reproducen cada hallazgo de la auditoría.
3. La valuación con IA depende de tener partidos de la liga. El dataset público no traía ninguno de
   las ligas sudamericanas; al sumarlos con una descarga propia de Transfermarkt, el error bajó un 20 %
   en la liga argentina, un 15 % en la brasileña y un 16 % en la colombiana. Para un club argentino,
   que sería el caso de uso natural, una versión productiva necesitaría esos datos de una fuente
   licenciada.
4. La IA sirve como referencia y como alerta, no como fuente de precio. Que la liquidación sea
   determinista es lo que permite usar modelos con 50 % de error relativo mediano sin poner en
   riesgo el dinero de los inversores.
5. El obstáculo principal no es técnico, sino regulatorio. La misma arquitectura es viable si
   se cambia el derecho que se tokeniza.

## 6.7 Limitaciones

- Los contratos solo se desplegaron en una red de prueba (Base Sepolia) y no tuvieron una auditoría
  profesional.
- El oráculo del evento de venta es un punto de confianza centralizado (ADR 0003).
- La demo simplifica la operación para que cualquiera la pruebe: una canilla reemplaza al KYC y
  una sola cuenta tiene todos los roles (5.8).
- El mercado secundario, la billetera ERC-4337, la señal de sentimiento, el oráculo de
  referencia y la detección de manipulación quedaron en etapa de diseño.
- El valor de Transfermarkt es una estimación de expertos, no un precio de transacción. Los partidos
  de las ligas sudamericanas salen de una descarga propia de Transfermarkt, válida solo para uso
  académico.
- No se confirmó que otras federaciones permitan el esquema.

## 6.8 Trabajo futuro

- Implementar la detección de manipulación sobre transacciones sintéticas (wash trading y pump
  and dump) y validar la señal de sentimiento contra cambios de valuación.
- Sumar a la valuación datos de contrato (años restantes), del club y de la selección, y una
  fuente licenciada de partidos del fútbol sudamericano.
- Adaptar `SaleDistributor` a eventos de cobro múltiples, para tokenizar derechos de formación.
- Verificación formal del reparto con Certora. Halmos ya prueba los controles de acceso, el
  reembolso único y el límite de la pausa, pero las propiedades del reparto (lo pagado nunca
  supera lo depositado y la proporcionalidad) no terminaron por ser no lineales (5.2.3).
- Medir el costo de gas del ciclo completo (aportes, cierre, informe, depósito y cobros) en la
  red de prueba. El despliegue ya está medido.
- Revisar los reglamentos de transferencias de otras federaciones.
