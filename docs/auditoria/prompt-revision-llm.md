# Prompt para la revisión con un segundo modelo (Gemini)

Pegar en Gemini este texto y, a continuación, el contenido de los cuatro archivos de
`contracts/src/`.

---

Sos auditor de contratos inteligentes. Revisá los cuatro contratos de Solidity 0.8.39 que
siguen (OpenZeppelin 5.4). Implementan un crowdfunding tokenizado para comprar el pase de un
jugador de fútbol:

- `KYCRegistry`: lista de cuentas verificadas.
- `PlayerToken`: ERC-20 que solo pueden tener cuentas verificadas; se congela al liquidar.
- `CampaignEscrow`: campaña todo o nada en stablecoin; si se llega al mínimo, los fondos van
  al club y cada inversor reclama sus tokens; si no, recupera su aporte.
- `SaleDistributor`: un oráculo informa el precio de venta P y las deducciones D, el club
  deposita (P − D) × α y cada inversor retira su parte quemando sus tokens.

Buscá vulnerabilidades (reentrada, control de accesos, redondeo, fondos inmovilizados, orden
de llamadas, denegación de servicio, supuestos sobre el token ERC-20) y errores de lógica
contra esa especificación. Por cada hallazgo indicá severidad (crítica, alta, media, baja o
informativa), función y línea, un escenario concreto de explotación y la corrección
propuesta. No informes como hallazgo algo que no puedas justificar con un escenario.

---

Por cada hallazgo de Gemini, verificar con un test de Foundry o con Slither antes de aceptarlo,
y registrar el resultado en `docs/05-riesgos.md`, sección 5.2.4.
