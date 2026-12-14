# 5. Seguridad, riesgos y gobernanza

> Alcance: los cuatro contratos de `contracts/src/` (266 líneas de código), el modelo de
> valuación de `src/valuation/` y la operación de la plataforma. Los contratos no se despliegan
> en ninguna red; todo se prueba en forma local.

## 5.1 Modelo de amenazas

| Activo | Amenaza | Vector | Control implementado | Test |
|---|---|---|---|---|
| Aportes en custodia | Reentrada al devolver o reclamar | Token ERC-20 con callbacks | `nonReentrant` + checks-effects-interactions + `SafeERC20` | `CampaignEscrowTest` |
| Aportes en custodia | Doble reclamo o doble devolución | Llamadas repetidas | Saldo en cero antes de transferir | `test_noSePuedeReclamarDosVeces` |
| Aportes en custodia | Fondos trabados | Stablecoin con comisión o cuenta del club bloqueada | Solo stablecoins estándar (G-H1); el club retira con patrón pull a la cuenta que indique (G-M1) | `test_GH1_*`, `test_GM1_*` |
| Producido de la venta | Pago doble o insolvencia | Venta informada con la campaña abierta | La venta exige campaña exitosa y la custodia no acepta aportes con el token congelado (G-H2) | `test_GH2_*` |
| Producido de la venta | Inversores cobran más de lo que financiaron | Campaña cerrada entre el mínimo y el objetivo | α proporcional a lo recaudado (G-M4) | `test_GM4_alphaProporcionalALoRecaudado` |
| Fondos del club | Un tercero mueve fondos aprobados | `transferFrom` con origen arbitrario | El depósito solo debita a quien llama (H-01) | `test_depositoSoloDebitaAQuienLlamaYNoAntesDelInforme` |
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
- **Tests y fuzzing:** Foundry, 48 tests, con 1.000 corridas por test de fuzzing.
- **Revisión manual asistida por IA:** Claude (Anthropic), con supervisión del autor.
- **Revisión con un segundo modelo:** Gemini (Google), con el prompt de
  [`auditoria/prompt-revision-llm.md`](auditoria/prompt-revision-llm.md). Resultados en la
  sección 5.2.4.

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
| H-01 | Alta | `reportSale` cobraba al club con `transferFrom(club, ...)`. Si el club aprobaba más de lo debido, el oráculo podía moverle fondos informando un precio mayor. | El oráculo solo informa. El depósito se hace con `depositProceeds()`, que debita a `msg.sender` (ver también G-M3). |
| H-02 | Alta | Si un inversor no reclamaba sus tokens antes de la venta, quedaba fuera de N: perdía su parte y los demás cobraban de más. | `CampaignEscrow` lleva `unclaimedTokens`, N los incluye, y `redeem` cobra los no reclamados con `consumeClaim` (solo lo puede llamar el liquidador). |
| H-03 | Media | Una cuenta con KYC revocado podía cobrar el producido de la venta. | `redeem` exige KYC vigente; los fondos quedan retenidos hasta regularizar. |
| H-04 | Media | Una cuenta con KYC revocado antes de reclamar no puede recibir tokens y su aporte queda inmovilizado hasta la venta. | **Aceptado:** es el comportamiento buscado para prevención de lavado; cobra en la liquidación si se regulariza. |
| H-05 | Media | El administrador puede otorgar `MINTER_ROLE` a cualquier cuenta y diluir a los tenedores. | **Operativo:** administrador en multifirma con timelock, y renuncia del rol de administración del token una vez configurado. |
| H-06 | Baja | Si el club no deposita, los inversores no pueden retirar. | **Operativo:** riesgo de contraparte cubierto con contrato y garantía fuera de la cadena (ADR 0003). Desde G-M3, el garante puede depositar directamente. |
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

Gemini revisó los cuatro contratos ya corregidos (después de H-01 a H-07) e informó 10
hallazgos. Para cada uno se escribió primero una prueba de concepto contra el código de ese
momento: **las 10 se reprodujeron**. Después se corrigió el código y cada prueba se convirtió
en un test de regresión en `contracts/test/SecondReview.t.sol`.

| Id | Severidad (Gemini) | Hallazgo | Verificación | Corrección | Test |
|---|---|---|---|---|---|
| G-H1 | Alta | Con una stablecoin con comisión por transferencia, lo registrado supera lo recibido: `finalize` revierte y los fondos quedan trabados. | Reproducido con una stablecoin de prueba que cobra 1 %. | `contribute` y `depositProceeds` comparan el saldo antes y después y rechazan el token si no coincide. Solo se admiten stablecoins estándar. | `test_GH1_rechazaStablecoinConComision` |
| G-H2 | Alta | Se podía informar la venta con la campaña abierta si el token ya tenía oferta, y después seguir aportando: los derechos superaban lo depositado. | Reproducido otorgando un segundo `MINTER_ROLE` (requiere un error de configuración, ver H-05). | `reportSale` exige campaña exitosa; la custodia rechaza aportes y cierre con el token congelado; el distribuidor verifica que la custodia sea del mismo token, stablecoin y club. | `test_GH2_*` (3 tests) |
| G-M1 | Media | `finalize` le transfería al club en la misma llamada: si la stablecoin bloquea la cuenta del club, la campaña no cierra nunca. | Reproducido con una stablecoin con lista de bloqueo. | `finalize` solo cambia el estado; el club retira con `withdrawProceeds(destino)`, una sola vez y a la cuenta que indique. | `test_GM1_*` (2 tests) |
| G-M2 | Media | Los tokens a reclamar se calculaban sobre el total y los de cada inversor por separado: quedaba un token fantasma por redondeo. Además, un aporte muy chico podía dar 0 tokens. | Reproducido: 1 unidad mínima de token sin dueño con 3 aportes de US$ 1 a US$ 3 por token; 0 tokens por 99 wei con una stablecoin de 18 decimales. | Cada inversor acumula sus tokens en `tokensOwed` y el total es la suma exacta; un aporte que no suma tokens revierte. | `test_GM2_*` (2 tests) |
| G-M3 | Media | Solo el club podía depositar el producido: si rota su tesorería o pierde la clave, los inversores quedan trabados con el token congelado. | Reproducido con un garante que no podía depositar. | Cualquiera puede depositar, siempre desde su propia cuenta, así que la protección de H-01 se mantiene. | `test_GM3_garanteDeposita`, `test_depositoSoloDebitaAQuienLlamaYNoAntesDelInforme` |
| G-M4 | Media | Si la campaña cerraba entre el mínimo y el objetivo, los inversores se quedaban con todo α habiendo financiado solo una parte. | Reproducido: con el 80 % del objetivo cobraban el 20 % completo. | Los tenedores reciben α × recaudado / objetivo; el resto queda para el club. La simulación de Python incorpora la misma regla (`effective_alpha`). | `test_GM4_alphaProporcionalALoRecaudado`, `test_alpha_efectivo_si_no_se_llega_al_objetivo` |
| G-B1 | Baja | Los constructores aceptaban un administrador nulo. | Reproducido. | Los tres constructores rechazan `address(0)`. | `test_GB1_adminNulo` |
| G-B2 | Baja | Deducciones mayores al precio (por ejemplo, parámetros invertidos) liquidaban en cero y congelaban el token sin vuelta atrás. | Reproducido. | `reportSale` revierte si D > P. Un jugador libre se informa como `reportSale(0, 0)`. Un flujo de dos pasos (propuesta y confirmación) queda como recomendación operativa. | `test_GB2_deduccionesMayoresAlPrecio`, `test_jugadorLibreLiquidaEnCero` |
| G-B3 | Baja | `burnFrom` permitía quemar tokens antes de la liquidación a quien tuviera el rol de liquidador. | Reproducido. | Se renombró a `burnForSettlement` y exige el token congelado. | `test_GB3_noSeQuemaAntesDeLiquidar` |
| G-I1 | Informativa | El valor por token informado no coincidía con lo que se pagaba en casos extremos de redondeo. | Reproducido: pago 1 y valor informado 2. | `valuePerTokenWad` se calcula sobre el monto que efectivamente se reparte. El polvo de redondeo (como mucho una unidad mínima por inversor) queda en el contrato: aceptado. | `test_GI1_valorPorTokenCoherente` |

**Lectura crítica.** La segunda revisión fue útil: encontró dos errores de diseño económico
(G-M4 y G-M2) que ni Slither ni la primera revisión habían detectado, porque no son patrones
de código sino desajustes con la especificación. G-H2 es real pero requiere un error de
configuración previo, así que en la práctica su severidad es media. Ningún hallazgo se aceptó
sin reproducirlo antes con un test.

#### Re-auditoría de las correcciones

Se le pidió a Gemini una segunda pasada: confirmar cada corrección y revisar solo el código
nuevo. Confirmó como resueltos G-M1, G-M4, G-B3 y los aspectos principales del resto, y
encontró **3 problemas nuevos introducidos por las correcciones**. Los tres se reprodujeron
con tests antes de corregirlos (`contracts/test/ReAudit.t.sol`).

| Id | Severidad | Hallazgo | Corrección | Test |
|---|---|---|---|---|
| N-1 | Media | La guarda de G-H2 en `finalize()` revertía si el token ya estaba liquidado: la campaña no podía pasar a fallida y los aportes quedaban trabados. | Con el token liquidado, `finalize()` cierra la campaña como fallida en el acto (nunca como exitosa) y los inversores recuperan sus aportes. | `test_N1_tokenLiquidadoCierraComoFallidaYDevuelve` |
| N-2 | Media | Con una stablecoin de 18 decimales y precio alto, un inversor podía dejar un remanente menor al costo de una unidad mínima de token: nadie más podía aportar (`ZeroTokens`) y la campaña fracasaba. | Ningún aporte puede dejar un remanente entre 0 y el costo de una unidad mínima de token; el objetivo tiene que cubrir al menos una unidad. | `test_N2_*` (2 tests) y `testFuzz_N2_remanenteSiempreCompletable` |
| N-3 | Baja | `withdrawProceeds(address(this))` marcaba el retiro como hecho y dejaba los fondos en la propia custodia. | Se rechaza la propia custodia como destino. | `test_N3_noSeRetiraALaPropiaCustodia` |

**Casos abiertos que señaló y se aceptan con un control fuera de la cadena:**

| Caso | Decisión |
|---|---|
| Stablecoins con rebase (G-H1) | La comprobación de saldo no detecta un rebase posterior. Se restringe la plataforma a stablecoins sin rebase (USDC o equivalente), punto 5 del checklist del comité. |
| Envíos directos al contrato sin usar las funciones (G-M3) | No se agrega una función de rescate, porque le daría a un administrador poder sobre los fondos de los inversores. Se documenta en las instrucciones al club y al garante. |
| Informe de venta en un solo paso (G-B2) | Errores de escala con D ≤ P no se detectan en la cadena. Control operativo: simulación del informe y doble firma antes de enviarlo (punto 8 del checklist). Un flujo de propuesta y confirmación con ventana de revisión queda como trabajo futuro. |
| Polvo de redondeo (G-I1) | Como mucho una unidad mínima de stablecoin por inversor queda en el contrato. Aceptado. |
| `AccessControl` en vez de `AccessControlDefaultAdminRules` (G-B1) | Recomendación para el despliegue: el administrador en multifirma evita la renuncia accidental; migrar a `AccessControlDefaultAdminRules` queda como mejora. |

#### Tercera pasada (cierre)

Gemini revisó las correcciones de N-1 a N-3 y las confirmó como resueltas, sin nuevas
vulnerabilidades ni regresiones. Solo mantuvo como supuestos residuales los casos abiertos
ya aceptados en la tabla anterior (stablecoins sin rebase, informe de venta en un solo paso,
envíos directos y polvo de redondeo). Con esto se cierra el ciclo de revisión con el segundo
modelo: 13 hallazgos en total, todos reproducidos con tests antes de corregirlos.

**Resultado de la auditoría:** sin hallazgos críticos abiertos. Los de severidad alta y media
de las dos revisiones y de la re-auditoría están corregidos y tienen test (48 tests en
Foundry). Los que siguen
abiertos son operativos (H-05, H-06) o aceptados (H-04, polvo de redondeo) y tienen un
control fuera de la cadena. Slither da 0 hallazgos.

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
5. **Stablecoin:** emisor regulado, sin comisiones por transferencia (los contratos rechazan las que cobran, G-H1) y sin rebase. Si tiene lista de bloqueo, el club retira a una cuenta habilitada (G-M1).
8. **Informe de venta:** doble control del monto y del orden de los parámetros antes de firmar, porque el informe congela el token (G-B2).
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
