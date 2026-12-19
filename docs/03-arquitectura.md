# 3. Arquitectura y contratos inteligentes

> Los contratos están en `contracts/src/` y los tests en `contracts/test/`.

## Componentes

```mermaid
flowchart LR
    INV[Inversor verificado] -- aporta stablecoin --> ESC[CampaignEscrow]
    KYC[KYCRegistry] -. habilita .-> ESC
    KYC -. habilita .-> TOK
    ESC -- éxito: el club retira --> CLUB[Club]
    ESC -- fracaso: devolución --> INV
    ESC -- emite --> TOK[PlayerToken]
    TOK <-- negocia --> MS[Mercado secundario<br/>libro de órdenes, solo diseño]
    ORA[Oráculo del evento de venta<br/>multifirma] -- informa P y D --> DIS[SaleDistributor]
    CLUB -- deposita (P − D) × α × recaudado/objetivo --> DIS
    DIS -- congela y quema --> TOK
    DIS -- retiro proporcional --> INV
```

| Contrato | Responsabilidad | Equivalente en Python |
|---|---|---|
| `KYCRegistry` | Lista de direcciones verificadas, administrada por un operador | — |
| `PlayerToken` | ERC-20 por jugador; solo lo tienen cuentas verificadas; guarda α; se congela al liquidar | — |
| `CampaignEscrow` | Campaña todo o nada: aportes, cierre, emisión de tokens o devolución | `economics.campaign` |
| `SaleDistributor` | Recibe la venta del oráculo, cobra al club (P − D) × α y paga a cada tenedor | `economics.liquidation` |
| `EmergencyPause` | Pausa de emergencia acotada (3 días, sin encadenar) que heredan la custodia y la distribución; nunca frena retiros | — |

## Flujo

1. El operador de KYC verifica a los inversores.
2. Los inversores aportan stablecoin a `CampaignEscrow` hasta el plazo o hasta llegar al objetivo.
3. `finalize()`: si se alcanzó el mínimo, el club retira lo recaudado con
   `withdrawProceeds(destino)` y cada inversor reclama sus tokens con `claimTokens()`; si no,
   cada uno recupera su aporte con `refund()`.
4. Mientras el jugador está en el club, los tokens se transfieren entre cuentas verificadas.
5. Al vender al jugador, el oráculo llama a `reportSale(P, D)`. El contrato calcula
   (P − D) × α × recaudado / objetivo, congela el token y fija el valor por token. N incluye
   los tokens que algún inversor todavía no reclamó.
6. El club (o un garante) deposita ese monto con `depositProceeds()`, desde su propia cuenta.
7. Cada inversor verificado llama a `redeem()`, que quema sus tokens (y cobra los que no
   había reclamado) y le paga su parte.

## Tests (hito de la fase)

| Caso del hito | Test |
|---|---|
| Campaña fallida con devolución de aportes | `CampaignEscrowTest.test_campaniaFallidaDevuelveLosAportes` |
| Campaña exitosa con emisión de tokens | `CampaignEscrowTest.test_campaniaExitosaEmiteTokens` |
| Venta con distribución proporcional | `SaleDistributorTest.test_ejemploBaseVentaConDistribucionProporcional` |

Además hay tests de KYC, control de accesos, doble reclamo, token congelado, dos tests de
fuzzing (tokens proporcionales al aporte y que lo pagado nunca supere lo depositado) y los
tests de regresión de la auditoría de la fase 5 y de la pausa de emergencia. En total, 60 tests (2 son de los contratos de la demo en testnet, `src/demo/`). Aparte, `test/halmos/` tiene las propiedades que se verifican con ejecución simbólica (sección 5.2.3).

## Mercado secundario (diseño)

El mercado secundario no se implementa. La decisión y sus motivos están en el
[ADR 0005](adr/0005-mercado-secundario-libro-de-ordenes.md).

**Elección: libro de órdenes operado por un PSAV, con liquidación en la cadena.** Un AMM
necesita liquidez permanente en un pool. Con tokens de un solo jugador, pocos tenedores y poco
volumen, ese pool sería chico, y en un pool chico es barato mover el precio, incluso con
préstamos flash. Un libro de órdenes no necesita que nadie aporte liquidez: si no hay
contraparte, la orden espera. Además, la RG CNV 1058 exige que la negociación pase por un PSAV
registrado (ver `docs/01-marco-regulatorio.md`).

| Elemento | Diseño |
|---|---|
| Libro de órdenes | Fuera de la cadena, operado por el PSAV. Órdenes límite firmadas por el inversor (EIP-712). |
| Liquidación | Entrega contra pago atómica en la cadena: un contrato de liquidación mueve el token y la stablecoin en la misma transacción. `PlayerToken` ya exige KYC en origen y destino. |
| Banda de precio justo | La del oráculo de referencia (`docs/04-ia.md`, 4.3). Una orden fuera de la banda no se rechaza, pero pasa a revisión. |
| Cortes automáticos | Se suspende la negociación de un token durante una hora si el precio se mueve más de un 20 % en 24 horas o sale de la banda. Reanudar requiere una subasta de apertura. |
| Límites | Monto máximo por orden y por día para cada cuenta, y ventana horaria de operación (checklist del comité, `docs/05-riesgos.md`, 5.4). |
| Fin de la negociación | Cuando se informa la venta del jugador, `PlayerToken` queda congelado y el libro se cierra. |
| Vigilancia | El sistema de detección de manipulación (`docs/04-ia.md`, 4.4) lee las operaciones liquidadas y genera alertas para revisión humana. |

## Billetera del usuario (diseño)

Cada inversor usa una **cuenta inteligente ERC-4337**:

- **Dirección verificada:** el KYC se registra sobre la dirección de la cuenta inteligente, no
  sobre la clave que la controla. Cambiar de clave no obliga a repetir el KYC.
- **Gas en stablecoin:** el PSAV actúa como *paymaster* y cobra el gas en la stablecoin, así el
  inversor no necesita tener el activo nativo de la red.
- **Recuperación:** guardianes (por ejemplo, el PSAV y un dispositivo del usuario) pueden rotar
  la clave si se pierde. Ninguno puede mover fondos por sí solo.
- **Límites propios:** la cuenta aplica límites de monto diario y exige una segunda firma para
  retiros grandes, en línea con la defensa en profundidad de la fase 5.
- **Claves de sesión:** permisos acotados en tiempo y monto para operar en el mercado sin firmar
  cada orden con la clave principal.
