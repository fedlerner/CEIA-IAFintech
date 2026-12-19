// SPDX-License-Identifier: MIT
pragma solidity ^0.8.39;

import {BaseTest} from "../Base.t.sol";
import {CampaignEscrow} from "../../src/CampaignEscrow.sol";

/// @notice Propiedades verificadas con ejecución simbólica (Halmos): cada `check_` se prueba
///         para todos los valores de sus parámetros dentro de los rangos indicados, no para
///         una muestra aleatoria como el fuzzing. Correr con `halmos --match-contract Symbolic`.
///         Las funciones `pesado_` (conservación y proporcionalidad del reparto) son no lineales
///         y no terminaron en 20 minutos con yices; se corren aparte con `--function pesado_`
///         y, mientras tanto, esas propiedades las cubre el fuzzing de `SaleDistributorTest`.
contract SymbolicTest is BaseTest {
    /// @dev Precio de venta acotado a US$ 10.000 millones (más que cualquier pase real).
    uint256 internal constant MAX_PRICE = 10_000_000_000 * USD;

    /// @notice (a) Lo pagado nunca supera lo depositado y el contrato entrega exactamente lo
    ///         que paga, para todo reparto de los aportes entre dos inversores. El precio de
    ///         venta queda fijo en cada corrida (ver `pesado_pagosNoSuperanDeposito_precio`):
    ///         con los dos símbolos a la vez el problema es no lineal y el solver no termina.
    function pesado_pagosNoSuperanDeposito_reparto(uint256 aliceAmt) public {
        vm.assume(aliceAmt > 0 && aliceAmt < TARGET);
        _liquidarYVerificar(aliceAmt, 3_333_333_333_333, 123_456_789_011);
    }

    /// @notice (a') Lo mismo para todo precio de venta y toda deducción, con un reparto fijo
    ///         de los aportes que no divide exacto (333.333 y 666.667 dólares).
    function pesado_pagosNoSuperanDeposito_precio(uint256 price, uint256 ded) public {
        vm.assume(price <= MAX_PRICE && ded <= price);
        _liquidarYVerificar(333_333 * USD, price, ded);
    }

    function _liquidarYVerificar(uint256 aliceAmt, uint256 price, uint256 ded) internal {
        _successfulCampaign(aliceAmt, TARGET - aliceAmt);
        _reportSale(price, ded);
        uint256 deposited = distributor.holdersAmount();
        uint256 before = usd.balanceOf(address(distributor));

        vm.prank(alice);
        uint256 payA = distributor.redeem();
        vm.prank(bob);
        uint256 payB = distributor.redeem();

        assert(payA + payB <= deposited);
        assert(before - usd.balanceOf(address(distributor)) == payA + payB);
        assert(token.totalSupply() == 0);
    }

    /// @notice (b) El pago es proporcional a los tokens: quien aportó más no cobra menos.
    function pesado_pagoMonotono(uint256 aliceAmt) public {
        vm.assume(aliceAmt > 0 && aliceAmt < TARGET);
        uint256 bobAmt = TARGET - aliceAmt;
        _successfulCampaign(aliceAmt, bobAmt);
        _reportSale(3_333_333_333_333, 0);
        vm.prank(alice);
        uint256 payA = distributor.redeem();
        vm.prank(bob);
        uint256 payB = distributor.redeem();
        if (aliceAmt <= bobAmt) assert(payA <= payB);
        else assert(payA >= payB);
    }

    /// @notice (c) Solo el club puede retirar lo recaudado, sea quien sea el que llama.
    function check_soloElClubRetira(address caller, address recipient) public {
        vm.assume(caller != club);
        _contribute(alice, TARGET);
        escrow.finalize();
        uint256 before = usd.balanceOf(address(escrow));
        vm.prank(caller);
        try escrow.withdrawProceeds(recipient) {
            assert(false);
        } catch {}
        assert(usd.balanceOf(address(escrow)) == before);
        assert(!escrow.proceedsWithdrawn());
    }

    /// @notice (d) El guardián no puede bloquear una operación. Después de una pausa, para
    ///         cualquier momento posterior: un nuevo intento antes de que termine la espera
    ///         revierte sin mover el vencimiento; durante la espera la operación no está
    ///         pausada; y recién después se puede volver a pausar.
    function check_pausaAcotada(uint32 dt) public {
        uint256 t0 = block.timestamp;
        vm.prank(guardian);
        escrow.pause();
        uint64 until = escrow.pausedUntil();
        assert(until == t0 + escrow.PAUSE_DURATION());

        vm.warp(t0 + dt);
        uint256 now_ = block.timestamp;
        // Durante la espera posterior al vencimiento no hay pausa.
        if (now_ >= until) assert(!escrow.isPaused());

        vm.prank(guardian);
        try escrow.pause() {
            // Solo se puede renovar una vez cumplida la espera completa.
            assert(now_ >= uint256(until) + escrow.PAUSE_COOLDOWN());
            assert(escrow.pausedUntil() == now_ + escrow.PAUSE_DURATION());
        } catch {
            // Un intento rechazado no cambia el vencimiento.
            assert(now_ < uint256(until) + escrow.PAUSE_COOLDOWN());
            assert(escrow.pausedUntil() == until);
        }
    }

    /// @notice (e) Ningún estado alcanzable deja retirar dos veces un reembolso.
    function check_reembolsoUnico(uint256 aliceAmt) public {
        vm.assume(aliceAmt > 0 && aliceAmt < MIN_RAISE);
        _contribute(alice, aliceAmt);
        vm.warp(deadline);
        escrow.finalize();
        assert(escrow.status() == CampaignEscrow.Status.Failed);
        uint256 before = usd.balanceOf(alice);
        vm.prank(alice);
        escrow.refund();
        assert(usd.balanceOf(alice) == before + aliceAmt);
        vm.prank(alice);
        try escrow.refund() {
            assert(false);
        } catch {}
        assert(usd.balanceOf(alice) == before + aliceAmt);
    }
}
