# 5. Seguridad, riesgos y gobernanza

> Alcance: los cuatro contratos de `contracts/src/` (266 líneas de código), el modelo de
> valuación de `src/valuation/` y la operación de la plataforma. Los contratos no se despliegan
> en ninguna red; todo se prueba en forma local.

## 5.1 Modelo de amenazas

| Activo | Amenaza | Vector | Control implementado | Test |
|---|---|---|---|---|
| Aportes en custodia | Reentrada al devolver o reclamar | Token ERC-20 con callbacks | `nonReentrant` + checks-effects-interactions + `SafeERC20` | `CampaignEscrowTest` |
| Aportes en custodia | Doble reclamo o doble devolución | Llamadas repetidas | Saldo en cero antes de transferir | `test_noSePuedeReclamarDosVeces` |
| Fondos del club | Un tercero mueve fondos aprobados | `transferFrom` con origen arbitrario | Solo el club deposita, desde su cuenta (H-01) | `test_soloElClubDepositaYNoAntesDelInforme` |
| Producido de la venta | Inversor pierde su parte por no reclamar | N calculado solo con tokens emitidos | N incluye los no reclamados (H-02) | `test_inversorQueNoReclamoCobraIgual` |
| Producido de la venta | Pago a cuenta sancionada | KYC revocado después de invertir | `redeem` exige KYC vigente (H-03) | `test_cuentaRevocadaNoCobraHastaRegularizarse` |
| Token | Tenencia por cuentas no verificadas | Transferencia a cualquier dirección | `_update` exige KYC de origen y destino | `PlayerTokenTest` |
| Token | Dilución por emisión arbitraria | Rol `MINTER_ROLE` mal asignado | Solo la custodia emite; administrador en multifirma (operativo) | `test_soloElMinterEmite` |
| Liquidación | Precio de venta falseado | Oráculo del evento de venta | Rol separado, informe único, evento auditable; riesgo abierto (ADR 0003) | `test_soloElOraculoInformaLaVenta` |
| Mercado secundario | Manipulación del precio, préstamos flash | AMM con poca liquidez | Diseño: banda de precio justo y cortes automáticos (fase 4) | Diseño |
| Valuación | El modelo de IA fija mal un precio | Error o sesgo del modelo | La IA solo sugiere; la liquidación usa el precio real y es determinista | `test_formulaConDeduccionesYAlphaParcial` |

**Por qué no aplica la manipulación con préstamos flash a la liquidación:** el monto a pagar
depende solo de lo que informa el oráculo y del saldo de tokens congelado al momento de la
venta. No se lee ningún precio de mercado dentro de la cadena.

## 5.2 Informe de auditoría

### Herramientas
- **Análisis estático:** Slither 0.11.6, con 102 detectores, sobre `contracts/src`.
- **Linter del compilador:** `forge lint`, incluido en `forge build`.
- **Tests y fuzzing:** Foundry, 29 tests, con 1.000 corridas por test de fuzzing.
- **Revisión manual asistida por IA:** Claude (Anthropic), con supervisión del autor.
- **Revisión con un segundo modelo:** Gemini (Google), con el prompt de
  [`auditoria/prompt-revision-llm.md`](auditoria/prompt-revision-llm.md). Los resultados se
  registran en la sección 5.2.4.

### 5.2.1 Hallazgos de Slither (primera corrida: 6)

| Detector | Severidad Slither | Ubicación | Resolución |
|---|---|---|---|
| `arbitrary-send-erc20` | Alta | `SaleDistributor.reportSale` | **Corregido (H-01).** |
| `divide-before-multiply` | Media | `SaleDistributor.reportSale` | **Corregido:** `valuePerTokenWad` se calcula en una sola expresión. |
| `incorrect-equality` | Media | `SaleDistributor.redeem` | **Falso positivo:** compara un saldo propio con cero, no un balance manipulable. Anotado en el código. |
| `timestamp` (3) | Baja | `CampaignEscrow` | **Aceptado:** el plazo de la campaña se mide en días y el margen de manipulación del validador es de segundos. Anotado en el código. |

Después de las correcciones, Slither da **0 hallazgos**. El CI corre Slither en cada push y
falla ante cualquier hallazgo nuevo de severidad baja o mayor.

### 5.2.2 Hallazgos de la revisión manual

| Id | Severidad | Descripción | Corrección |
|---|---|---|---|
| H-01 | Alta | `reportSale` cobraba al club con `transferFrom(club, ...)`. Si el club aprobaba más de lo debido, el oráculo podía moverle fondos informando un precio mayor. | El oráculo solo informa. El club deposita con `depositProceeds()`, que exige `msg.sender == club`. |
| H-02 | Alta | Si un inversor no reclamaba sus tokens antes de la venta, quedaba fuera de N: perdía su parte y los demás cobraban de más. | `CampaignEscrow` lleva `unclaimedTokens`, N los incluye, y `redeem` cobra los no reclamados con `consumeClaim` (solo lo puede llamar el liquidador). |
| H-03 | Media | Una cuenta con KYC revocado podía cobrar el producido de la venta. | `redeem` exige KYC vigente; los fondos quedan retenidos hasta regularizar. |
| H-04 | Media | Una cuenta con KYC revocado antes de reclamar no puede recibir tokens y su aporte queda inmovilizado hasta la venta. | **Aceptado:** es el comportamiento buscado para prevención de lavado; cobra en la liquidación si se regulariza. |
| H-05 | Media | El administrador puede otorgar `MINTER_ROLE` a cualquier cuenta y diluir a los tenedores. | **Operativo:** administrador en multifirma con timelock, y renuncia del rol de administración del token una vez configurado. |
| H-06 | Baja | Si el club no deposita, los inversores no pueden retirar. | **Operativo:** riesgo de contraparte cubierto con contrato y garantía fuera de la cadena (ADR 0003). |
| H-07 | Informativa | El compilador 0.8.28 está dentro del rango del aviso SOL-2026-7 (optimizador vía IR). | Se pasó a **solc 0.8.39** (ADR 0004). No se usa `via_ir` ni ensamblador. |

Cada corrección tiene su test en `contracts/test/SaleDistributor.t.sol`, en la sección
"Hallazgos de la auditoría".

### 5.2.3 Contraste con los cinco pilares de validación de la cursada

| Pilar | Aplicación en este trabajo |
|---|---|
| 1. Modelos sobre el bytecode de la EVM | No aplicado. Los contratos no se despliegan, así que no hay bytecode de producción para analizar. Queda como control previo al despliegue. |
| 2. Redes neuronales de grafos (GNN) | No aplicado al código. Se usa el mismo enfoque de grafos en el diseño de detección de manipulación del mercado secundario (fase 4). |
| 3. LLM + RAG | Revisión manual con Claude y segunda revisión con Gemini, siempre confirmadas con Slither y tests, nunca aceptadas sin verificar. |
| 4. Ejecución simbólica guiada por IA | Parcial: el fuzzing de invariantes de Foundry cubre las dos propiedades contables principales. La ejecución simbólica (Halmos) queda como trabajo futuro. |
| 5. Verificación formal | No aplicada por alcance. Las invariantes a formalizar son: (a) lo pagado nunca supera lo depositado; (b) la suma de pagos es proporcional a los tokens; (c) solo el club puede depositar. Las dos primeras ya están probadas por fuzzing. |

### 5.2.4 Revisión con un segundo modelo de lenguaje

> Pendiente: completar con la respuesta de Gemini al prompt de
> [`auditoria/prompt-revision-llm.md`](auditoria/prompt-revision-llm.md). Por cada hallazgo
> anotar si se confirmó con un test o con Slither, y si se descartó, por qué.

**Resultado de la auditoría:** sin hallazgos críticos abiertos. Los de severidad alta están
corregidos y tienen test; los de severidad media y baja que siguen abiertos son operativos y
tienen un control fuera de la cadena.

## 5.3 Defensa en profundidad

| Capa | Control |
|---|---|
| 1. Diseño | Liquidación determinista separada de la IA; patrón pull; token congelado al liquidar; contratos chicos y sin actualizaciones (no son proxies). |
| 2. Código | OpenZeppelin 5.4, `ReentrancyGuard`, `SafeERC20`, errores tipados, solc 0.8.39 sin `via_ir`. |
| 3. Aseguramiento continuo | CI con tests, fuzzing, `forge fmt`, Slither y tests de Python en cada push. |
| 4. Operación | Roles privilegiados en multifirma, timelock para cambios de roles, KYC fuera de la cadena con revocación. |
| 5. Monitoreo | Eventos en cada paso (aportes, cierre, informe, depósito, retiros) para conciliar y auditar fuera de la cadena. |

## 5.4 Checklist del comité de riesgos antes de desplegar

1. **Bytecode:** el código desplegado coincide con el auditado (verificación en el explorador) y se compiló con solc 0.8.39.
2. **Roles:** `DEFAULT_ADMIN_ROLE`, `KYC_OPERATOR_ROLE` y `SALE_ORACLE_ROLE` en multifirmas distintas, sin cuentas personales; `MINTER_ROLE` solo en la custodia y `SETTLER_ROLE` solo en la distribución.
3. **Oráculo del evento de venta:** firmantes independientes del club, respaldo documental de la transferencia y plazo de impugnación antes del depósito.
4. **Límites de movimiento de fondos:** tope por aporte y por inversor, y ventanas horarias para el informe de venta y el depósito.
5. **Stablecoin:** emisor regulado, sin comisiones por transferencia y con lista de bloqueo conocida.
6. **Pruebas:** todos los tests y Slither en verde sobre el commit exacto que se despliega.
7. **Respuesta a incidentes:** responsables, canal de aviso a inversores y procedimiento ante un informe de venta erróneo.

## 5.5 Riesgos de los modelos de IA (NIST AI RMF e ISO/IEC 42001)

| Función NIST AI RMF | Aplicación a la valuación de jugadores |
|---|---|
| Gobernar | Responsable del modelo, versión del dataset y del código registradas; la IA nunca decide un pago (separación entre sugerencia y liquidación). |
| Mapear | Uso previsto: referencia para fijar el objetivo de la campaña, valuar intercambios y la banda del mercado secundario. Uso no previsto: fijar el precio de liquidación. |
| Medir | MAE y MAPE en test temporal, por edad y por liga; explicabilidad con SHAP; sesgo documentado en ligas con poca cobertura (por ejemplo, la argentina). |
| Gestionar | Reentrenamiento periódico, monitoreo de deriva del error por segmento y revisión humana de toda valuación usada en un intercambio. |

ISO/IEC 42001 pide un sistema de gestión de IA con política, evaluación de impacto, controles
sobre datos y ciclo de vida, y mejora continua. En este trabajo se cubren la evaluación de
impacto (5.1 y 5.5), la trazabilidad de datos (dataset público con licencia CC0 y versión) y
la documentación del ciclo de vida (`docs/04-ia.md`). La certificación queda fuera del alcance.

## 5.6 KYC y prevención de lavado de activos

- Solo cuentas verificadas pueden aportar, recibir, transferir o cobrar tokens; la revocación
  congela la cuenta en todo el ciclo.
- En Argentina aplicarían las resoluciones de la UIF para sujetos obligados del mercado de
  capitales y para PSAV: identificación del cliente, perfil transaccional, monitoreo y reporte
  de operaciones sospechosas. La detección de manipulación de la fase 4 alimenta ese monitoreo.
- Los eventos de los contratos permiten reconstruir el historial completo de cada cuenta para
  un reporte.
