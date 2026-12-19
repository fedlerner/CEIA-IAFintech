import { Demo } from "./demo";
import { Simulator } from "./simulator";
import { Valuations } from "./valuations";

export default function Home() {
  return (
    <main>
      <header>
        <div>
          <h1>Crowdfunding tokenizado para la compra de pases</h1>
          <div className="muted small">
            Prototipo del trabajo final de IA aplicado a FinTech (CEIA, FIUBA). Corre en la red de
            prueba Base Sepolia: los fondos no tienen valor.
          </div>
        </div>
      </header>
      <div className="card notice small">
        Proyecto académico. El art. 18ter del reglamento de transferencias de la FIFA prohíbe hoy que
        terceros participen de la venta de jugadores. Ver el informe final en el repositorio.
      </div>
      <Demo />
      <Simulator />
      <Valuations />
      <p className="muted small" style={{ marginTop: 32 }}>
        Contratos: KYCRegistry, PlayerToken, CampaignEscrow y SaleDistributor, con pausa de
        emergencia (Solidity 0.8.39, OpenZeppelin 5.4). La valuación usa XGBoost entrenado con datos públicos de Transfermarkt.
      </p>
    </main>
  );
}
