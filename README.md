# Synchronous FIFO

A parameterizable synchronous FIFO (first-in first-out buffer) in SystemVerilog, with a self-checking testbench.

## Design

`FIFO_Design.sv` implements `syn_fifo`, a single-clock-domain FIFO using the standard **extra-bit pointer** scheme:

- Read and write pointers are `$clog2(DEPTH)+1` bits wide — one bit wider than needed to address the memory.
- The extra (MSB) bit tracks wrap-around count, so `full` and `empty` can be distinguished without wasting a memory slot:
  - `empty` — read and write pointers are exactly equal.
  - `full` — pointers' address bits match but their wrap bits differ.
- Reset is **active-low, synchronous** (`rst == 0` clears the pointers).
- Writes and reads are gated by `!full` / `!empty` respectively, so overflow/underflow are silently blocked at the RTL level rather than corrupting state.

### Parameters

| Parameter    | Default | Description                  |
|--------------|---------|-------------------------------|
| `DEPTH`      | 8       | Number of entries the FIFO holds |
| `DATA_WIDTH` | 8       | Bit width of each entry       |

### Ports

| Signal      | Dir | Description                          |
|-------------|-----|---------------------------------------|
| `clk`       | in  | Clock                                 |
| `rst`       | in  | Active-low synchronous reset          |
| `w_en`      | in  | Write enable                          |
| `r_en`      | in  | Read enable                           |
| `data_in`   | in  | Write data                            |
| `data_out`  | out | Read data (registered, valid 1 cycle after `r_en`) |
| `full`      | out | FIFO is full — writes are blocked     |
| `empty`     | out | FIFO is empty — reads are blocked     |

## Verification

`FIFO_Synchronous_TB.sv` is a self-checking testbench built around a `$queue`-based reference model (`ref_q`) that mirrors the expected FIFO contents. Every read compares `data_out` against the reference model's popped value and tracks pass/fail counts.

Test sequence:

1. **Alternating write/read** — 10 iterations of randomized write-then-read.
2. **Fill to capacity** — write `DEPTH` items back-to-back, check `full` asserts.
3. **Overflow** — attempt a write while full, confirm it's rejected.
4. **Drain to empty** — read `DEPTH` items back-to-back, check `empty` asserts.
5. **Underflow** — attempt a read while empty, confirm it's suppressed.
6. **Simultaneous read + write** — assert `w_en` and `r_en` in the same cycle, verify correct interleaving.
7. **Burst write then burst read** — back-to-back full-depth burst in each direction.
8. **Reset mid-operation** — assert reset with entries in flight, confirm the FIFO comes back empty.

Waveforms are dumped to `dump.vcd` for inspection in a viewer (e.g. GTKWave).

### Running the testbench

With any SystemVerilog simulator, e.g. Icarus Verilog:

```
iverilog -g2012 -o sim FIFO_Design.sv FIFO_Synchronous_TB.sv
vvp sim
```

Expected output ends with a summary line, e.g.:

```
========================================
  RESULT: N passed  |  0 failed
========================================
```

## Status

RTL and testbench are complete and passing. Not yet run through a synthesis flow.
