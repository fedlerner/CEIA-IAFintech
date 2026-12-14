# 3. Arquitectura y contratos inteligentes

> Borrador. Los contratos están en `contracts/src/` y los tests en `contracts/test/`.

## Componentes

```mermaid
flowchart LR
    INV[Inversor verificado] -- aporta stablecoin --> ESC[CampaignEscrow]
    KYC[KYCRegistry] -. habilita .-> ESC
    KYC -. habilita .-> TOK
    ESC -- éxito: el club retira --> CLUB[Club]
    ESC -- fracaso: devolución --> INV
    ESC -- emite --> TOK[PlayerToken]
    TOK <-- negocia --> MS[Mercado secundario<br/>solo diseño]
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
tests de regresión de la auditoría de la fase 5. En total, 48 tests.

## Fuera del alcance de la implementación (solo diseño)

- **Mercado secundario:** libro de órdenes o AMM, con cortes automáticos ante variaciones
  bruscas de precio. Pendiente de diseño en este documento.
- **Billetera del usuario:** abstracción de cuentas (ERC-4337).

Las decisiones de arquitectura están en [`adr/`](adr/).
