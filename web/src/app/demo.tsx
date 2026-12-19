"use client";

import { useEffect, useState } from "react";
import { isAddress, keccak256, toHex, zeroAddress, type Address } from "viem";
import {
  useConnect, useConnection, useConnectors, useDisconnect, usePublicClient,
  useReadContracts, useSwitchChain, useWriteContract,
} from "wagmi";
import { abis, deployments } from "@/lib/generated";
import { dateTime, parseAmount, parseUsd, shortAddr, tokens, TOKEN_DECIMALS, USD_DECIMALS, usd } from "@/lib/format";
import { DEMO_CHAIN, type SupportedChainId } from "@/lib/wagmi";

const STATUS = ["Abierta", "Exitosa", "Fallida"] as const;
const GUARDIAN_ROLE = keccak256(toHex("GUARDIAN_ROLE"));
const SALE_ORACLE_ROLE = keccak256(toHex("SALE_ORACLE_ROLE"));

export function Demo() {
  const { address, chainId, isConnected } = useConnection();
  const connectors = useConnectors();
  const connect = useConnect();
  const disconnect = useDisconnect();
  const switchChain = useSwitchChain();
  const write = useWriteContract();

  const activeChain: SupportedChainId =
    isConnected && chainId && deployments[chainId] ? (chainId as SupportedChainId) : DEMO_CHAIN.id;
  const d = deployments[activeChain];
  const client = usePublicClient({ chainId: activeChain });
  const me: Address = address ?? zeroAddress;
  const wrongChain = isConnected && chainId !== undefined && !deployments[chainId];

  const [log, setLog] = useState<string>("");
  const [busy, setBusy] = useState(false);
  const [amount, setAmount] = useState("1.000");
  const [to, setTo] = useState("");
  const [sendAmt, setSendAmt] = useState("100");
  const [price, setPrice] = useState("60.000");
  const [ded, setDed] = useState("3.000");
  // Reloj propio: sin él, los botones que dependen del plazo (cerrar, aportar) no cambian al
  // vencer si las lecturas de la cadena no cambian y React no vuelve a renderizar.
  const [nowSec, setNowSec] = useState(() => Math.floor(Date.now() / 1000));
  useEffect(() => {
    const id = setInterval(() => setNowSec(Math.floor(Date.now() / 1000)), 5_000);
    return () => clearInterval(id);
  }, []);

  const e = d && { address: d.escrow, abi: abis.CampaignEscrow, chainId: activeChain } as const;
  const t = d && { address: d.token, abi: abis.PlayerToken, chainId: activeChain } as const;
  const u = d && { address: d.stablecoin, abi: abis.TestUSD, chainId: activeChain } as const;
  const s = d && { address: d.distributor, abi: abis.SaleDistributor, chainId: activeChain } as const;
  const f = d && { address: d.faucet, abi: abis.DemoFaucet, chainId: activeChain } as const;
  const k = d && { address: d.kyc, abi: abis.KYCRegistry, chainId: activeChain } as const;

  const reads = useReadContracts({
    allowFailure: false,
    query: { enabled: !!d, refetchInterval: 15_000 },
    contracts: d ? [
      { ...e!, functionName: "raised" },
      { ...e!, functionName: "target" },
      { ...e!, functionName: "minRaise" },
      { ...e!, functionName: "deadline" },
      { ...e!, functionName: "status" },
      { ...e!, functionName: "contributions", args: [me] },
      { ...e!, functionName: "tokensOwed", args: [me] },
      { ...e!, functionName: "proceedsWithdrawn" },
      { ...t!, functionName: "alphaBps" },
      { ...t!, functionName: "balanceOf", args: [me] },
      { ...t!, functionName: "name" },
      { ...u!, functionName: "balanceOf", args: [me] },
      { ...u!, functionName: "allowance", args: [me, d.escrow] },
      { ...f!, functionName: "onboarded", args: [me] },
      { ...k!, functionName: "isVerified", args: [me] },
      { ...s!, functionName: "saleReported" },
      { ...s!, functionName: "proceedsDeposited" },
      { ...s!, functionName: "salePrice" },
      { ...s!, functionName: "deductions" },
      { ...s!, functionName: "holdersAmount" },
      { ...s!, functionName: "supplyAtSale" },
      { ...e!, functionName: "isPaused" },
      { ...e!, functionName: "pausedUntil" },
      { ...s!, functionName: "isPaused" },
      { ...s!, functionName: "pausedUntil" },
      { ...e!, functionName: "club" },
      { ...t!, functionName: "hasRole", args: [GUARDIAN_ROLE, me] },
      { ...s!, functionName: "hasRole", args: [SALE_ORACLE_ROLE, me] },
    ] : [],
  });

  if (!d) {
    return (
      <section className="card">
        <h2>Demo en la cadena</h2>
        <p className="muted">Los contratos todavía no están desplegados en {DEMO_CHAIN.name}.</p>
      </section>
    );
  }

  const r = (reads.data ?? []) as unknown[];
  const [raised, target, minRaise, deadline, status, myContribution, myOwed, withdrawn, alphaBps,
    myTokens, playerName, myUsd, allowance, onboarded, verified, saleReported, deposited,
    salePrice, deductions, holdersAmount, supplyAtSale, escrowPaused, escrowPausedUntil,
    distPaused, distPausedUntil, club, isGuardianRole, isOracleRole] = r as [
      bigint, bigint, bigint, bigint, number, bigint, bigint, boolean, number,
      bigint, string, bigint, bigint, boolean, boolean, boolean, boolean,
      bigint, bigint, bigint, bigint, boolean, bigint, boolean, bigint, Address, boolean, boolean];
  const loaded = r.length > 0;
  const now = BigInt(nowSec);
  // Cada control se muestra según el rol en la cadena, no según una dirección fija: el
  // guardián y el oráculo pueden ser multifirmas distintas del club.
  const isClub = isConnected && loaded && address?.toLowerCase() === club.toLowerCase();
  const isGuardian = isConnected && loaded && isGuardianRole;
  const isOracle = isConnected && loaded && isOracleRole;
  const roles = [isClub && "club", isOracle && "oráculo", isGuardian && "guardián"].filter(Boolean).join(", ");
  const canFinalize = loaded && status === 0 && (now >= deadline || raised >= target);
  // El contrato rechaza aportes vencido el plazo o completo el objetivo, aunque nadie haya
  // llamado todavía a finalize(): se deshabilita el botón para no mandar una transacción que revierte.
  const acceptsContributions = loaded && status === 0 && now < deadline && raised < target;
  const contributeValue = parseUsd(amount);
  const remaining = loaded && target > raised ? target - raised : 0n;
  // La custodia toma como mucho lo que falta para el objetivo: el saldo se compara con eso.
  const toDebit = contributeValue === null ? null : contributeValue < remaining ? contributeValue : remaining;
  const overBalance = loaded && toDebit !== null && toDebit > myUsd;
  const myPayout = loaded && supplyAtSale > 0n ? ((myTokens + myOwed) * holdersAmount) / supplyAtSale : 0n;
  const explorer = DEMO_CHAIN.blockExplorers?.default.url;
  const sendTokens = parseAmount(sendAmt, TOKEN_DECIMALS);
  const sendOverBalance = loaded && sendTokens !== null && sendTokens > myTokens;
  // P y D: el cero es válido (jugador libre, P = D = 0), pero un texto inválido no.
  const saleP = parseAmount(price, USD_DECIMALS);
  const saleD = parseAmount(ded, USD_DECIMALS);
  const saleError =
    saleP === null || saleD === null ? "P y D tienen que ser importes válidos (0 o más)." :
    saleD > saleP ? "Las deducciones no pueden superar al precio de venta." : "";

  async function run(label: string, steps: (() => Promise<`0x${string}`>)[]) {
    setBusy(true);
    try {
      for (const step of steps) {
        setLog(`${label}: firmá en tu billetera…`);
        const hash = await step();
        setLog(`${label}: esperando confirmación (${shortAddr(hash)})…`);
        const rcpt = await client!.waitForTransactionReceipt({ hash });
        if (rcpt.status !== "success") throw new Error("la transacción revirtió");
      }
      setLog(`${label}: listo.`);
      await reads.refetch();
    } catch (err) {
      const msg = err instanceof Error ? (err as { shortMessage?: string }).shortMessage ?? err.message : String(err);
      setLog(`${label}: ${msg}`);
    } finally {
      setBusy(false);
    }
  }

  const w = write.mutateAsync;
  const until = dateTime;
  const pct = loaded && target > 0n ? Number((raised * 10_000n) / target) / 100 : 0;
  const minPct = loaded && target > 0n ? Number((minRaise * 10_000n) / target) / 100 : 0;

  return (
    <section className="card">
      <div style={{ display: "flex", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
        <h2>Campaña: {loaded ? playerName : "…"}</h2>
        <div>
          {!isConnected ? (
            <button disabled={!connectors[0]} onClick={() => connect.mutate({ connector: connectors[0] })}>
              Conectar billetera
            </button>
          ) : (
            <span className="small">
              {shortAddr(address)} {roles && <span className="pill warn">{roles}</span>}{" "}
              <button className="secondary" onClick={() => disconnect.mutate()}>Desconectar</button>
            </span>
          )}
        </div>
      </div>

      {!connectors[0] && <p className="small bad">Instalá MetaMask u otra billetera para operar.</p>}
      {wrongChain && (
        <p className="small">
          <span className="bad">Tu billetera está en otra red.</span>{" "}
          <button onClick={() => switchChain.mutate({ chainId: DEMO_CHAIN.id })}>Cambiar a {DEMO_CHAIN.name}</button>
        </p>
      )}

      <div className="grid">
        <div className="stat"><div className="label">Estado</div><div className="value">{loaded ? STATUS[status] : "…"}</div></div>
        <div className="stat"><div className="label">Recaudado</div><div className="value">{usd(raised, 0)} tUSD</div></div>
        <div className="stat"><div className="label">Objetivo / mínimo</div><div className="value">{usd(target, 0)} / {usd(minRaise, 0)}</div></div>
        <div className="stat"><div className="label">α tokenizado</div><div className="value">{loaded ? alphaBps / 100 : "…"} %</div></div>
        <div className="stat"><div className="label">Cierre</div><div className="value small">{loaded ? dateTime(deadline) : "…"}</div></div>
      </div>
      <div className="bar"><div style={{ width: `${Math.min(pct, 100)}%` }} /><span className="min" style={{ left: `${minPct}%` }} /></div>
      <div className="muted small">{pct.toFixed(1)} % del objetivo. La línea marca el mínimo: si no se llega, se devuelven los aportes.</div>
      {loaded && (escrowPaused || distPaused) && (
        <div className="notice small" style={{ marginTop: 10 }}>
          <strong className="warn">Pausa de emergencia.</strong>{" "}
          {escrowPaused && <>Los aportes están suspendidos hasta el {until(escrowPausedUntil)}. </>}
          {distPaused && <>El informe de venta está suspendido hasta el {until(distPausedUntil)}. </>}
          Los retiros, reclamos, devoluciones y cobros siguen funcionando.
        </div>
      )}

      {isConnected && !wrongChain && loaded && (
        <>
          <h2 style={{ marginTop: 20 }}>Tu cuenta</h2>
          <div className="grid">
            <div className="stat"><div className="label">KYC</div><div className={`value ${verified ? "ok" : "bad"}`}>{verified ? "Verificada" : "Sin verificar"}</div></div>
            <div className="stat"><div className="label">tUSD</div><div className="value">{usd(myUsd)}</div></div>
            <div className="stat"><div className="label">Aportado</div><div className="value">{usd(myContribution)}</div></div>
            <div className="stat"><div className="label">Tokens (por reclamar)</div><div className="value">{tokens(myTokens)} ({tokens(myOwed)})</div></div>
          </div>

          <h2 style={{ marginTop: 20 }}>1. Verificarse</h2>
          <div className="muted small">En producción el KYC lo hace un PSAV. En la demo, una canilla te verifica y te da 10.000 tUSD de prueba (una vez por cuenta).</div>
          <div className="row">
            <button disabled={busy || onboarded} onClick={() => run("Verificación", [() => w({ ...f!, functionName: "onboard" })])}>
              {onboarded ? "Ya verificada" : "Verificarme y recibir tUSD"}
            </button>
          </div>

          <h2 style={{ marginTop: 20 }}>2. Aportar</h2>
          <div className="row">
            <input value={amount} onChange={(x) => setAmount(x.target.value)} aria-label="Monto en tUSD" />
            <span className="small muted">tUSD</span>
            <button
              disabled={busy || !acceptsContributions || escrowPaused || !verified || !toDebit || overBalance}
              onClick={() => {
                const v = toDebit!;
                const steps: (() => Promise<`0x${string}`>)[] = [];
                // Permiso por el monto exacto, no ilimitado: si la custodia tuviera una falla,
                // no podría tomar más de lo que el inversor decidió aportar. Si quedó un permiso
                // distinto (por ejemplo, uno ilimitado de la versión anterior), se reemplaza.
                if (allowance !== v) steps.push(() => w({ ...u!, functionName: "approve", args: [d.escrow, v] }));
                steps.push(() => w({ ...e!, functionName: "contribute", args: [v] }));
                run("Aporte", steps);
              }}
            >Aportar</button>
          </div>
          {contributeValue === null && amount.trim() !== "" && (
            <div className="small bad">Monto inválido: usá coma para los decimales y punto para los miles (por ejemplo, 1.500,50).</div>
          )}
          {overBalance && <div className="small bad">El monto supera tu saldo de tUSD.</div>}
          {contributeValue !== null && remaining > 0n && contributeValue > remaining && (
            <div className="muted small">Solo faltan {usd(remaining)} tUSD para el objetivo: la custodia toma ese monto y no te debita el resto.</div>
          )}
          {status === 0 && !acceptsContributions && (
            <div className="muted small">La campaña ya no recibe aportes (venció el plazo o se llegó al objetivo). Falta cerrarla en el paso 3.</div>
          )}

          <h2 style={{ marginTop: 20 }}>3. Cierre de la campaña</h2>
          <div className="muted small">Cualquiera puede cerrarla al vencer el plazo o al llegar al objetivo.</div>
          <div className="row">
            <button disabled={busy || !canFinalize} onClick={() => run("Cierre", [() => w({ ...e!, functionName: "finalize" })])}>Cerrar campaña</button>
            <button disabled={busy || status !== 1 || myOwed === 0n || saleReported} onClick={() => run("Reclamo de tokens", [() => w({ ...e!, functionName: "claimTokens" })])}>Reclamar tokens</button>
            <button disabled={busy || status !== 2 || myContribution === 0n} onClick={() => run("Devolución", [() => w({ ...e!, functionName: "refund" })])}>Recuperar mi aporte</button>
          </div>

          <h2 style={{ marginTop: 20 }}>4. Transferir tokens</h2>
          <div className="muted small">El token solo se mueve entre cuentas verificadas: probá enviar a una sin KYC y la transacción revierte.</div>
          <div className="row">
            <input style={{ width: 300 }} placeholder="0x… destino" value={to} onChange={(x) => setTo(x.target.value)} />
            <input value={sendAmt} onChange={(x) => setSendAmt(x.target.value)} aria-label="Tokens" />
            <button
              disabled={busy || !verified || !isAddress(to) || myTokens === 0n || saleReported || !sendTokens || sendOverBalance}
              onClick={() => run("Transferencia", [() => w({ ...t!, functionName: "transfer", args: [to as Address, sendTokens!] })])}
            >Enviar</button>
          </div>
          {sendTokens === null && sendAmt.trim() !== "" && <div className="small bad">Cantidad de tokens inválida.</div>}
          {sendOverBalance && <div className="small bad">La cantidad supera tus tokens.</div>}

          <h2 style={{ marginTop: 20 }}>5. Venta del jugador y cobro</h2>
          {saleReported ? (
            <div className="grid">
              <div className="stat"><div className="label">Precio de venta P</div><div className="value">{usd(salePrice, 0)}</div></div>
              <div className="stat"><div className="label">Deducciones D</div><div className="value">{usd(deductions, 0)}</div></div>
              <div className="stat"><div className="label">Para los tenedores</div><div className="value">{usd(holdersAmount, 0)}</div></div>
              <div className="stat"><div className="label">Te corresponde</div><div className="value ok">{usd(myPayout)}</div></div>
            </div>
          ) : (
            <div className="muted small">Todavía no se informó la venta. Lo hace el oráculo (en la demo, la cuenta del club).</div>
          )}
          {saleReported && myOwed > 0n && (
            <div className="muted small">Tus tokens sin reclamar se liquidan directamente al cobrar.</div>
          )}
          <div className="row">
            <button disabled={busy || !saleReported || !deposited || !verified || myTokens + myOwed === 0n} onClick={() => run("Cobro", [() => w({ ...s!, functionName: "redeem" })])}>Cobrar</button>
            {saleReported && !deposited && <span className="small warn">Falta que el club deposite el monto de la venta.</span>}
            {saleReported && !verified && myTokens + myOwed > 0n && (
              <span className="small bad">Tu cuenta no tiene KYC vigente: el cobro queda retenido hasta que se regularice.</span>
            )}
          </div>

          {(isGuardian || isClub || isOracle) && (
            <div className="card" style={{ marginTop: 20 }}>
              <h2>Panel de roles ({roles})</h2>
              {isGuardian && (
                <>
                  <div className="muted small">
                    Guardián. Pausa de emergencia: suspende aportes o el informe de venta por 3 días como
                    máximo (con 1 día de espera entre pausas). Nunca bloquea retiros.
                  </div>
                  <div className="row">
                    <button className="secondary" disabled={busy || escrowPaused} onClick={() => run("Pausa de la campaña", [() => w({ ...e!, functionName: "pause" })])}>Pausar campaña</button>
                    <button className="secondary" disabled={busy || !escrowPaused} onClick={() => run("Reanudación de la campaña", [() => w({ ...e!, functionName: "unpause" })])}>Reanudar campaña</button>
                    <button className="secondary" disabled={busy || distPaused} onClick={() => run("Pausa del informe de venta", [() => w({ ...s!, functionName: "pause" })])}>Pausar informe de venta</button>
                    <button className="secondary" disabled={busy || !distPaused} onClick={() => run("Reanudación del informe de venta", [() => w({ ...s!, functionName: "unpause" })])}>Reanudar informe de venta</button>
                  </div>
                </>
              )}
              {isClub && (
                <div className="row">
                  <button disabled={busy || status !== 1 || withdrawn} onClick={() => run("Retiro de lo recaudado", [() => w({ ...e!, functionName: "withdrawProceeds", args: [me] })])}>Retirar lo recaudado</button>
                </div>
              )}
              {isOracle && (
                <div className="row">
                  <span className="small">P</span><input value={price} onChange={(x) => setPrice(x.target.value)} />
                  <span className="small">D</span><input value={ded} onChange={(x) => setDed(x.target.value)} />
                  <button
                    disabled={busy || status !== 1 || saleReported || distPaused || saleError !== ""}
                    onClick={() => run("Informe de venta", [() => w({ ...s!, functionName: "reportSale", args: [saleP!, saleD!] })])}
                  >Informar venta</button>
                  {saleError && <span className="small bad">{saleError}</span>}
                </div>
              )}
              {isClub && (
                <div className="row">
                  <button
                    disabled={busy || !saleReported || deposited}
                    onClick={() => run("Depósito", [
                      () => w({ ...u!, functionName: "mint", args: [me, holdersAmount] }),
                      () => w({ ...u!, functionName: "approve", args: [d.distributor, holdersAmount] }),
                      () => w({ ...s!, functionName: "depositProceeds" }),
                    ])}
                  >Depositar {usd(holdersAmount, 0)} tUSD</button>
                  <span className="muted small">En la demo el club se emite los tUSD que le faltan.</span>
                </div>
              )}
            </div>
          )}
        </>
      )}

      {log && <div className="log">{log}</div>}
      <p className="muted small" style={{ marginTop: 14 }}>
        Red: {activeChain === DEMO_CHAIN.id ? DEMO_CHAIN.name : "local (anvil)"}.
        {explorer && activeChain === DEMO_CHAIN.id && (
          <> Contratos: <a href={`${explorer}/address/${d.escrow}`} target="_blank" rel="noreferrer">custodia</a>,{" "}
            <a href={`${explorer}/address/${d.token}`} target="_blank" rel="noreferrer">token</a>,{" "}
            <a href={`${explorer}/address/${d.distributor}`} target="_blank" rel="noreferrer">distribución</a>.</>
        )}
      </p>
    </section>
  );
}
