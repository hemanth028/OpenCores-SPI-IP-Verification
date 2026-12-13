# SPI IP Verification Environment

## Overview

A complete **SystemVerilog-based verification environment** developed to verify the **OpenCores SPI IP**. The project focuses on validating the SPI controller's Wishbone interface, SPI data transfers, configuration modes, and transaction-level behavior.

## Verification Environment

The testbench follows a modular, class-based architecture with separate components for stimulus generation, bus driving, SPI monitoring, checking, and coverage.

```text
                    +----------------------+
                    |     SPI Testbench    |
                    +----------+-----------+
                               |
                    +----------v-----------+
                    |      Generator       |
                    |   Transactions       |
                    +----------+-----------+
                               |
                    +----------v-----------+
                    |         BFM          |
                    | Wishbone + SPI Drive |
                    +----------+-----------+
                               |
                               v
                    +----------------------+
                    |   OpenCores SPI IP   |
                    |         DUT          |
                    +----------+-----------+
                               |
              +----------------+----------------+
              |                                 |
      +-------v--------+                +-------v--------+
      |    SPI Monitor |                | Wishbone/Data  |
      | MOSI / MISO /  |                |    Monitor     |
      |     SCK        |                |                |
      +-------+--------+                +-------+--------+
              |                                 |
              +----------------+----------------+
                               |
                    +----------v-----------+
                    |     Scoreboard       |
                    | Transaction Checking |
                    +----------------------+

                    +----------------------+
                    | Functional Coverage  |
                    |       + SVA          |
                    +----------------------+
```

## Verification Features

### Coverage Results

<img width="1643" height="1191" alt="{12F69A59-6A1B-4815-A717-3C6EF05D79C3}" src="https://github.com/user-attachments/assets/8a13bf71-bd5e-47a2-a7b8-91ada289f2ae" />


### Gaps that cannot be closed with legal stimulus

The items below are the known unreachable cases. The remaining statement, branch and condition misses, and any toggle misses not listed here, have not been analysed individually.

**Toggle**

| Signal | Reason |
|---|---|
| `clkcnt[11]` | The largest clock divider is `0x7FF` (11 bits), so bit 11 is never used. |
| `mstr`, `spcr[4]` | The master-mode bit is forced to 1 on reset and on every write (`spcr <= dat_i \| 8'h10`). |
| `rreg[7:0]` | The register is declared but never used in the RTL. |
| `spsr[5:4]` | These status bits are tied to 0 (`assign spsr[5:4] = 2'b00`). |

**Expression**

| Expression | Uncovered term | Reason |
|---|---|---|
| `cyc_i & stb_i` | `cyc_i = 0` | It needs `stb_i` asserted without `cyc_i`. `STB_I` is only valid inside an active `CYC_I`, so this is not legal Wishbone. |
| `((wb_acc & adr_i==2) & ack_o) & we_i` | `wb_acc = 0` | It needs `ack_o = 1` with no active request. The DUT generates `ack_o` only from `wb_acc` (`ack_o <= wb_acc & ~ack_o`), and a compliant master holds the request until `ack_o`. |

**FSM**

| State / Transition | Reason |
|---|---|
| `st3` (`2'b10`) and `st3 -> st0` | No transition in the RTL ever enters state `2'b10`. The branch is only a safety net that returns the FSM to idle after an illegal state, so it is unreachable with legal stimulus. |

### SystemVerilog Assertions

Eight concurrent assertions are bound to the DUT and check the following:

* `ack_one_cycle` — `ACK` is asserted for exactly one clock cycle per access.
* `write_en_ack` — every Wishbone write receives an `ACK`.
* `read_gets_ack` — every Wishbone read receives an `ACK`.
* `read_data_known` — read data contains no `X`/`Z` when `ACK` is returned.
* `sck_low_when_disabled` — `SCK` stays low while SPI is disabled.
* `fsm_idle_when_disabled` — the FSM returns to idle when SPI is disabled.
* `sck_stable_state01` — `SCK` holds its value in the first half of a clock period unless enabled.
* `sck_toggle_state01` — `SCK` toggles in FSM state `01` on an enable tick.

### Additional Assertions (added for mutation testing)

Five more concurrent assertions were added to the same bound `spi_sva` module. They are listed separately because they were written after the mutation results showed which bugs the original checkers missed.

* `MOSI MSB first` — at every shift edge, `MOSI` equals the bit of the byte taken from the write FIFO.
* `SCK half period` — the spacing between enable ticks inside a frame follows the SPR/SPRE divider table.
* `idle SCK level` — when idle, `SCK` equals `CPOL`.
* `frame length` — exactly 8 shift edges occur per frame.
* `ICNT interrupt` — the transfer interrupt matches a small reference model of the ICNT counter.

### Functional Coverage

Functional coverage is implemented in three covergroups that exercise SPI configurations, register accesses, and FIFO conditions:

* **Transaction coverage:** Wishbone address, read/write, `CPOL`, `CPHA`, `SPR`, and `SPRE`, with `CPOL` × `CPHA` and `CPOL` × `CPHA` × `SPR` crosses.
* **Register access coverage:** SPCR, SPSR, data FIFO, and SPER read/write combinations, `SPIE` and `SPE` settings, `ICNT` values, SPSR flag-clear values, and the write/read FIFO full, empty, and collision flags.
* **Clock-rate coverage:** `SPR` × `SPRE` cross sampled when data is pushed to the write FIFO.
  
## Testing

Mutation testing measures whether the verification environment actually notices bugs. Six single-line bugs are injected into the RTL with compile-time macros (`` `ifdef BUG_n ``). Without any `BUG_n` defined, the RTL is identical to the original.

| ID | Injected bug | Where |
|---|---|---|
| `BUG_1` | CPOL: idle `sck_o` forced to 0 instead of `cpol` | idle state |
| `BUG_2` | CPHA: first-edge condition inverted (`~cpha`) | idle state |
| `BUG_3` | Clock divider: SPR=1 reload value `1` changed to `2` | divider table |
| `BUG_4` | MOSI bit order: `treg[7]` changed to `treg[0]` | `mosi_o` |
| `BUG_5` | Frame length: bit counter reload `7` changed to `6` (7-bit frame) | idle state |
| `BUG_6` | Interrupt count: transfer counter decrements by 2 instead of 1 | `tcnt` |

### Results

| ID | Original checkers only | After adding the new assertions |
|---|---|---|
| `BUG_1` CPOL | Detected only by simulation timeout, no checker fired | Detected by the idle-`SCK` assertion |
| `BUG_2` CPHA | Detected by the scoreboard | Detected by the scoreboard (still no assertion for it) |
| `BUG_3` Divider | **Escaped** | Detected by the half-period assertion |
| `BUG_4` MOSI order | **Escaped** | Detected by the MOSI assertion |
| `BUG_5` Frame length | Detected only by simulation timeout, no checker fired | Detected by the MOSI and frame-length assertions |
| `BUG_6` Interrupt count | **Escaped** | Detected by the ICNT reference-model assertion |

* Original environment: 3 of 6 detected, and only `BUG_2` by a real checker.
* After the additions: 6 of 6 detected, on every seed run (3 seeds with the original run, 1 seed re-checked after the final merge).
* The unmutated baseline passes with 150/150 scoreboard matches and no assertion errors.

### Notes and limitations

* The new assertions were written after seeing which mutants escaped, so the 6/6 result shows the gaps were closed, not that the original environment was sufficient.
* Six hand-picked bugs is a small mutant set. It shows the checkers react to these bugs, not that all bugs would be caught.
* While preparing the baseline, a testbench bug was found: the RX FIFO drain loops in `fifo_burst` read one entry too many, which left stale entries and caused about 50% scoreboard mismatches. A `drain_rx()` task in `spi_bfm.sv` fixes it.
* The coverage results above were measured after the mutation-testing changes, so they include the drain fix and the added assertions (8 original + 5 added = 13 assertions).

## Project Objective

The objective of this project is to build a reusable verification environment around an existing OpenCores SPI IP and verify its functional behavior. This is achieved through transaction-based stimulus, monitoring, scoreboard checking, assertions, and functional coverage.
