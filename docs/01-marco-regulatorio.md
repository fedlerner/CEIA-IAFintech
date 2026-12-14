# 1. Marco regulatorio y estado del arte

> Relevamiento a diciembre de 2026. El trabajo tiene enfoque académico: la restricción de
> FIFA forma parte del análisis y no se busca operar el esquema en el fútbol federado.

## 1.1 FIFA: propiedad e influencia de terceros

El Reglamento sobre el Estatuto y la Transferencia de Jugadores (RSTP) prohíbe dos cosas
desde 2015:

- **Art. 18bis (influencia de terceros, TPI):** ningún club puede firmar un contrato que le
  permita a un tercero influir en su independencia o en sus políticas sobre contrataciones y
  transferencias.
- **Art. 18ter (propiedad de terceros, TPO):** ni el club ni el jugador pueden acordar con un
  tercero que este tenga derecho a cobrar, total o parcialmente, una compensación por una
  futura transferencia del jugador entre clubes, ni derechos relacionados con transferencias
  futuras o con su monto.

Un inversor que compra un token cuyo valor depende del precio de una venta futura del jugador
es, en los términos del art. 18ter, un tercero con derechos sobre esa compensación. **El
modelo del trabajo es TPO en su forma pura.**

FIFA publicó un [manual sobre TPI y TPO](https://www.fifa.com/legal/media-releases/fifa-publishes-first-ever-manual-on-third-party-influence-and-ownership)
con los criterios de interpretación.

### Casos

| Caso | Qué pasó | Relevancia |
|---|---|---|
| **RFC Seraing y Doyen Sports** | En 2015 el club belga cedió a Doyen una parte de los derechos económicos de varios jugadores. FIFA lo sancionó con 150.000 francos suizos y una prohibición de inscribir jugadores durante cuatro períodos. El TAS confirmó la sanción en 2017 ([CAS 2016/A/4490](https://www.tas-cas.org/fileadmin/user_upload/Media_Release_4490.pdf)) y redujo la prohibición; el Tribunal Federal suizo la mantuvo. | Es el precedente directo: un fondo de inversión con participación en ventas futuras. |
| **Tribunal de Apelación de Bruselas** | [Rechazó](https://www.inside.fifa.com/media-releases/fifa-welcomes-brussels-court-of-appeal-ruling-on-fifa-s-tpo-and-tpi-rules) el planteo de Seraing contra las reglas de TPO y TPI. | Las reglas sobrevivieron a los cuestionamientos de derecho europeo. |
| **TJUE, caso Seraing (2025)** | [Resolvió](https://www.pinsentmasons.com/en-gb/out-law/news/cjeu-ruling-review-court-of-arbitration-for-sport) que los laudos del TAS impuestos por FIFA tienen que poder revisarse ante tribunales nacionales cuando se aplica el derecho de la UE. | No invalida la prohibición, pero abre la puerta a revisarla judicialmente en Europa. |

### Reforma del RSTP de 2027

FIFA [aprobó](https://inside.fifa.com/en/news/bureau-council-new-regulatory-framework-global-football-transfer-system-2027)
un nuevo RSTP que rige desde el 1 de enero de 2027, negociado con FIFPRO, clubes y ligas tras
el fallo Diarra. Los resúmenes publicados ([Pinsent Masons](https://www.pinsentmasons.com/en-gb/out-law/analysis/fifa-new-transfer-rules),
[Kaufman & Canoles](https://www.kaufcan.com/newsroom/news/sports-entertainment-client-alert-fifas-2027-transfer-system-overhaul))
no mencionan cambios en TPO ni en TPI, así que el trabajo asume que siguen vigentes. Sí trae un
cambio que afecta el modelo económico: el **nuevo art. 21bis** obliga al club vendedor a pagarle
al jugador el 5 % de la transferencia cuando gana menos de 150.000 euros por año. Es una
deducción más sobre el precio de venta (ver 1.5).

## 1.2 CNV: el token como valor negociable

Un token que da derecho a una parte del resultado de un negocio ajeno, ofrecido al público, es
un valor negociable en los términos de la Ley de Mercado de Capitales. Para ofrecerlo al
público en Argentina hace falta un régimen de oferta pública.

| Norma | Qué establece | Impacto |
|---|---|---|
| **RG CNV 1069/2025** ([Boletín Oficial](https://www.boletinoficial.gob.ar/detalleAviso/primera/326947/20250613), [análisis de Marval](https://www.marval.com/Publicacion/nuevo-regimen-de-tokenizacion-de-valores-negociables-17235)) | Sandbox de un año para la representación digital (en DLT) de fideicomisos financieros y fondos comunes cerrados con oferta pública cuyos activos subyacentes sean activos reales. La representación digital no crea un valor nuevo. La negociación y la custodia se hacen a través de PSAV registrados. | Habilita la forma: un **fideicomiso financiero** que tenga los derechos y emita certificados tokenizados. No resuelve el problema de FIFA. |
| **Etapas posteriores** (RG 1081 y 1087 de 2025) | La CNV amplió el régimen a otros valores negociables. | Más instrumentos tokenizables (por ejemplo, obligaciones negociables). |
| **RG CNV 1058/2025** ([CNV](https://www.argentina.gob.ar/noticias/regulacion-de-los-proveedores-de-servicios-de-activos-virtuales-psav)) | Registro obligatorio de PSAV, requisitos de patrimonio, custodia segregada, seguridad informática con auditoría anual y prevención de lavado. Vigencia plena desde el 31/12/2025. | El mercado secundario del diseño solo puede operar a través de un PSAV registrado. |
| **Ley 27.739 y resoluciones UIF** | Los PSAV son sujetos obligados: identificación del cliente, perfil transaccional y reporte de operaciones sospechosas. | Fundamenta el KYC obligatorio de los contratos (`KYCRegistry`) y la retención de fondos de cuentas revocadas. |

## 1.3 Modelos similares

| Modelo | Qué es | Diferencia con este trabajo |
|---|---|---|
| **Fan tokens** (Socios/Chiliz) | Tokens de clubes con derechos de voto en consultas menores y beneficios. [Estudio sobre participación](https://arxiv.org/abs/2404.08906); [efecto de eventos en precios](https://arxiv.org/pdf/2403.15810). | No dan derechos económicos sobre jugadores; su precio depende de la demanda especulativa. |
| **Fondos de TPO anteriores a 2015** (Doyen y otros) | Fondos privados que compraban porcentajes de los derechos económicos de jugadores, muy usados en Sudamérica, España y Portugal. | Mismo derecho económico, pero para inversores calificados y sin mercado secundario. Es lo que FIFA prohibió. |
| **Win Investments y la AFA (2024)** ([beincrypto](https://es.beincrypto.com/afa-tokeniza-derechos-formacion-blockchain/)) | Alianza para tokenizar los **derechos de formación y el mecanismo de solidaridad** de los clubes formadores. | Esos derechos pertenecen al club por reglamento FIFA y no son una compensación por la transferencia que se cede a un tercero; es la vía que el mercado encontró para no chocar con el art. 18ter. |
| **Argentinos Juniors y Win (2026)** ([El Economista](https://eleconomista.com.ar/deportes/argentinos-juniors-token-plantel-evitar-sad-n95394/amp), [Forbes](https://forbescentroamerica.com/2026/06/01/anuncian-acuerdo-historico-para-la-tokenizacion-de-activos-deportivos)) | Primero se anunció una "bolsa de jugadores" con tokens sobre hasta el 30 % del valor de mercado del plantel. El esquema que se anunció después es un **bono deportivo del club**, respaldado por derechos de TV, premios, imagen y solidaridad, en el que los tenedores "no adquieren derecho alguno sobre los jugadores". | Muestra en la práctica cómo un esquema parecido a este trabajo se reformula como deuda del club para quedar fuera de TPO. Es la alternativa principal que se evalúa en la fase 6. |
| **Fantex (EE. UU., 2013 a 2017)** ([SEC](https://www.sec.gov/Archives/edgar/data/0001573683/000155837016004003/fntx-20151231x10k.htm)) | Acciones registradas ante la SEC que seguían los ingresos de marca de deportistas individuales. | Antecedente de registro como valor negociable de un derecho sobre ingresos de un deportista; tuvo baja liquidez y se discontinuó. |
| **Tokenización inmobiliaria en Argentina** | Fideicomisos con certificados tokenizados bajo el régimen de la CNV. | Misma estructura legal (fideicomiso + PSAV) aplicada a un activo sin restricciones de federaciones. |

## 1.4 Bibliografía sobre valuación y tokenización

- **Valuación de jugadores con ML:** [Bayesian ensemble](https://arxiv.org/abs/2206.13246);
  [IA explicable para el valor de mercado](https://arxiv.org/html/2311.04599);
  [qué monitorear para predecir el valor futuro](https://arxiv.org/abs/2212.11041);
  [pronóstico de calidad y valor](https://arxiv.org/html/2502.07528v3). Todos usan datos de
  Transfermarkt y modelos de árboles o ensambles, en línea con la fase 4.
- **Tokenización de activos reales:** [SoK de tokenización RWA](https://arxiv.org/html/2604.06608v2);
  [exploración de RWA](https://arxiv.org/abs/2503.01111); y dos trabajos sobre la falta de
  liquidez de los mercados secundarios de RWA ([1](https://arxiv.org/pdf/2508.11651),
  [2](https://arxiv.org/pdf/2606.01131)), que justifican los cortes automáticos y la banda de
  precio del diseño.

## 1.5 Matriz de restricciones

| Norma | Qué restringe | Impacto en el diseño | Dónde se refleja |
|---|---|---|---|
| FIFA RSTP art. 18ter (TPO) | Terceros con derechos sobre compensaciones por transferencias futuras | El modelo no es aplicable hoy en el fútbol federado; enfoque académico y análisis de alternativas | Alcance de la hoja de ruta; fase 6 |
| FIFA RSTP art. 18bis (TPI) | Influencia de terceros sobre decisiones de transferencia | Los tenedores no votan ni deciden la venta; las protecciones son de información y precio mínimo, no de control | `economics/protections.py` |
| FIFA RSTP, mecanismo de solidaridad | 5 % de la transferencia a los clubes formadores | Deducción por defecto sobre el precio de venta | `Deductions.solidarity_rate` |
| FIFA RSTP 2027, art. 21bis | 5 % de la transferencia para jugadores que ganan menos de 150.000 euros por año | Nueva deducción a partir de 2027 | `Deductions.player_share_rate` |
| Ley de Mercado de Capitales y RG CNV 1069 | Oferta pública de valores negociables | Emisión a través de un fideicomiso financiero con certificados tokenizados | `docs/03-arquitectura.md` |
| RG CNV 1058 (PSAV) | Intermediación, custodia y negociación de activos virtuales | El mercado secundario y la billetera operan a través de un PSAV registrado | Diseño del mercado secundario |
| Ley 27.739 y UIF | Prevención de lavado y KYC | Solo cuentas verificadas; retención de fondos de cuentas revocadas | `KYCRegistry`, `PlayerToken`, `SaleDistributor.redeem` |

## 1.6 ¿Dónde sí podría aplicarse?

| Ámbito | Situación | Viabilidad del esquema |
|---|---|---|
| **Derechos de formación y solidaridad** (fútbol) | Son del club por reglamento; ya hay un caso en el mercado (Win y la AFA). | Alta: cambia el activo (ingresos por formación en lugar de la venta) pero el diseño técnico es el mismo. |
| **Deuda del club respaldada por ingresos** | Bono con flujos de TV, premios e imagen, como el de Argentinos Juniors en 2026. | Alta: no da derechos sobre jugadores. El inversor pierde la exposición directa al valor del jugador. |
| **Otros deportes de equipo** | El art. 18ter es de FIFA; cada federación tiene su propio reglamento de transferencias. | A evaluar caso por caso: hay que revisar el reglamento de cada federación (básquet, vóley, rugby, hockey) antes de afirmar que no hay una prohibición equivalente. |
| **Deportistas individuales** (tenis, boxeo, golf, deportes electrónicos) | No hay transferencias entre clubes; el activo serían los ingresos futuros del deportista, como en Fantex. | Media: el modelo de liquidación cambia de un evento de venta a un flujo de ingresos, y aparecen riesgos de conflicto de interés con el propio deportista. |

**Supuestos del trabajo** (hito de la fase): (1) se asume un marco hipotético en el que el art.
18ter no aplica; (2) la emisión se haría como fideicomiso financiero tokenizado bajo el régimen
de la CNV, con un PSAV registrado; (3) la stablecoin es estándar, regulada y sin rebase; (4) el
oráculo del evento de venta se apoya en el contrato de transferencia registrado en FIFA TMS.
