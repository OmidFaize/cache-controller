# Direct-Mapped Write-Back Cache Controller in VHDL

A 256-byte direct-mapped, write-back, write-allocate cache, designed in VHDL and tested on a Xilinx Spartan-3E FPGA at 50 MHz. A 12-state controller handles CPU reads and writes, detects hits and misses, refills 32-byte blocks from main memory, and writes modified blocks back before replacing them.

The design was tested on the board with an embedded logic analyzer (ChipScope Pro) and in RTL simulation with a self-checking testbench. The cycle counts match on all eight test transactions.

**Team:** Omid Faize and Nikolas Vlachos<br>
**Tools:** VHDL, Xilinx ISE 13.4, CORE Generator, ChipScope Pro (ICON, ILA, VIO), GHDL

## Results

Request-to-ready latency, measured on the FPGA with ChipScope (20 ns per cycle):

| Operation | Cycles | Latency |
|---|---:|---:|
| Write hit | 3 | 60 ns |
| Read hit | 4 | 80 ns |
| Write miss, empty line | 99 | 1,980 ns |
| Read miss, clean or empty line | 100 | 2,000 ns |
| Write miss, dirty line | 227 | 4,540 ns |
| Read miss, dirty line | 228 | 4,560 ns |

A dirty read miss is a 128-cycle write-back, a 96-cycle refill and 4 cycles of request handling. Evicting a dirty block raises the penalty over a read hit from 1,920 ns to 4,480 ns, which is the price a write-back cache pays for sending fewer writes to main memory.

## Architecture

[![Cache subsystem internal block diagram](docs/diagrams/cache_subsystem_block_diagram.png)](docs/diagrams/cache_subsystem_block_diagram.png)

*Click any image in this README to open it at full size.*

| Parameter | Implementation |
|---|---|
| Cache | 256 bytes: 8 direct-mapped lines x 32 bytes |
| Policy | Write-back, write-allocate |
| CPU interface | 16-bit byte address, 8-bit data |
| Address fields | Tag `[15:8]`, index `[7:5]`, offset `[4:0]` |
| Line metadata | 8-bit tag, valid bit, dirty bit |
| Cache storage | 256 x 8 single-port block RAM, one-cycle synchronous read |
| Main memory | 32 KiB of on-chip block RAM behind a simplified SDRAM-style interface |

The controller latches each request and uses the index to select a line. A hit requires that line to be valid and its stored tag to match the requested one. The rest of the datapath follows from what a miss needs:

- **Memory address mux:** uses the stored (old) tag during write-back and the requested (new) tag during refill, so modified data returns to the block it came from.
- **Cache address mux:** uses the CPU offset for a normal access and a 5-bit counter to step through all 32 bytes of a block transfer.
- **Cache input mux:** selects CPU data on a write and main-memory data on a refill. The CPU's write data is held in a register for the whole miss.

## Controller state machine

[![Cache controller state diagram](docs/diagrams/fsm_state_diagram.png)](docs/diagrams/fsm_state_diagram.png)

| Path | States | Cost |
|---|---|---|
| Write hit | `IDLE`, `COMPARE`, `HIT_WRITE` | 3 cycles |
| Read hit | `IDLE`, `COMPARE`, `HIT_READ_ADDR`, `HIT_READ_WAIT` | 4 cycles |
| Write-back | `WB_BRAM_ADDR`, `WB_BRAM_WAIT`, `WB_MEM_PREP`, `WB_MEM_STROBE` | 4 cycles x 32 bytes = 128 |
| Refill | `FILL_MEM_PREP`, `FILL_MEM_STROBE`, `FILL_BRAM_WRITE` | 3 cycles x 32 bytes = 96 |

After the last refilled byte, the controller stores the new tag, sets valid, clears dirty, and finishes the original request through the normal hit states. In the diagram, `WB_BRAM_PREP` and `WB_BRAM_STROBE` are the states named `WB_MEM_PREP` and `WB_MEM_STROBE` in the VHDL.

## More design diagrams

**Module interfaces**

[![Symbol diagrams of every module](docs/diagrams/symbols.png)](docs/diagrams/symbols.png)

| Request-handling process | SRAM organization (conceptual) |
|---|---|
| [![Cache controller process diagram](docs/diagrams/process_diagram.png)](docs/diagrams/process_diagram.png) | [![SRAM internal block diagram](docs/diagrams/sram_internal_block_diagram.png)](docs/diagrams/sram_internal_block_diagram.png) |

The SRAM diagram shows how a 256 x 8 memory works in principle. The actual storage is a generated Xilinx block RAM.

## Verification

Eight directed transactions cover write and read hits, misses into empty lines, clean replacement, and dirty eviction on both a write and a read.

| # | Request | What it checks | FPGA cycles | Simulation cycles |
|---:|---|---|---:|---:|
| 1 | Write `0xAA` to `0x1100` | Miss into an empty line, then write | 99 | 99 |
| 2 | Write `0xBB` to `0x1102` | Write hit in the same block | 3 | 3 |
| 3 | Read `0x1100` | Read hit, returns `0xAA` | 4 | 4 |
| 4 | Read `0x1102` | Read hit, returns `0xBB` | 4 | 4 |
| 5 | Read `0x3346` | Miss into an empty line | 100 | 100 |
| 6 | Read `0x4444` | Clean replacement of the line from test 5 | 100 | 100 |
| 7 | Write `0xCC` to `0x5504` | Dirty eviction of block `0x1100`, then refill and write | 227 | 227 |
| 8 | Read `0x6606` | Dirty eviction of block `0x5500`, then refill and read | 228 | 228 |

**On the FPGA.** A 72-bit ILA bus captures the FSM state, word counter, hit/valid/dirty flags, stored tag, addresses and cache data. VIO drives reset and triggers each request. Test 7 is the key check: the write-back uses the old block's addresses, starting at `0x1100`, and the refill then starts at the new block, `0x5500`.

| Write-back to the old block | Switch to refilling the new block |
|---|---|
| [![ChipScope capture of the test 7 write-back](docs/chipscope/t7_writeback_old_block.png)](docs/chipscope/t7_writeback_old_block.png) | [![ChipScope capture of the test 7 refill](docs/chipscope/t7_refill_new_block.png)](docs/chipscope/t7_refill_new_block.png) |

More captures: [99-cycle write miss](docs/chipscope/t1_write_miss_99_cycles.png), [write hit](docs/chipscope/t2_write_hit.png), [read hit](docs/chipscope/t3_read_hit.png), [96-cycle refill](docs/chipscope/t6_refill_96_cycles.png), [227-cycle dirty write miss](docs/chipscope/t7_dirty_miss_227_cycles.png), [228-cycle dirty read miss](docs/chipscope/t8_dirty_miss_228_cycles.png).

**In simulation.** The [testbench](sim/tb_project1.vhd) runs the unmodified VHDL with models in place of the Xilinx cores. It checks cycle counts and read data, and logs every main-memory write. The [log](sim/sim_transcript.txt) shows `0xAA` and `0xBB` written back to `0x1100` and `0x1102` in test 7, and `0xCC` to `0x5504` in test 8.

<details>
<summary>Simulation waveforms</summary>

All eight transactions:

[![Simulation overview of all eight transactions](docs/simulation/sim_overview.png)](docs/simulation/sim_overview.png)

Test 7, switching from write-back to refill:

[![Simulated write-back timing](docs/simulation/timing_writeback.png)](docs/simulation/timing_writeback.png)
</details>

## FPGA implementation

| Resource (XC3S500E-FG320-5) | Used |
|---|---|
| Slices | 426 of 4,656 (9%) |
| 4-input LUTs | 512 of 9,312 (5%) |
| Block RAMs | 20 of 20 (100%), 16 of them for main memory |

These figures include the ChipScope cores. The worst post-route path is 12.155 ns (about 82 MHz), inside the 20 ns clock period.

## Limitations and next steps

- **Main memory is on-chip.** `sdram_controller` adapts requests to block RAM and does not implement an external SDRAM protocol. Only address bits `[14:0]` reach the 32 KiB memory, so addresses that differ only in bit 15 share a location.
- **One request at a time.** The controller ignores new requests while busy, so the CPU must wait for `cpu_rdy`.
- **Read hits could take 3 cycles.** The cache data is already valid in `HIT_READ_ADDR`, so `HIT_READ_WAIT` can be removed.
- **Write-back could be faster.** Overlapping the next cache read with the current memory write would shorten the 4-cycle loop.
- **Timing constraint.** The constraints file sets only the clock pin. A 50 MHz `PERIOD` constraint should be added.

## Repository guide

| Path | Contents |
|---|---|
| [`rtl/cache_controller.vhd`](rtl/cache_controller.vhd) | State machine, tag/valid/dirty storage, hit detection, address muxes |
| [`rtl/project1_top.vhd`](rtl/project1_top.vhd) | Top level, write-data register, cache input mux, debug wiring |
| [`rtl/sdram_controller.vhd`](rtl/sdram_controller.vhd) | Memory-interface adapter |
| [`rtl/main_memory.vhd`](rtl/main_memory.vhd) | 32 KiB synchronous memory |
| [`rtl/CPU_gen.vhd`](rtl/CPU_gen.vhd) | CPU request generator (supplied by the course) |
| [`ip/`](ip/) | CORE Generator settings for the cache RAM, ICON, ILA and VIO |
| [`constraints/`](constraints/), [`chipscope/`](chipscope/), [`bitstream/`](bitstream/) | Clock pin, ChipScope Analyzer project, ready-to-load `.bit` file |
| [`sim/`](sim/) | GHDL testbench, core models, run script, log |

## Running it

**Simulation** (GHDL 4.1)

```sh
cd sim
./run_sim.sh            # add --vcd=wave.vcd to save waveforms
```

**Hardware** (Xilinx ISE 13.4 with ChipScope Pro)

1. Create an ISE project for XC3S500E, package FG320, speed grade -5. Add `rtl/*.vhd` and `constraints/project1.ucf`, and set `project1_top` as the top module. The clock is on pin C9.
2. Regenerate the four cores from `ip/*.xco`, then synthesize, implement and generate the programming file. To skip the build, use `bitstream/project1_top.bit`.
3. Program the FPGA over JTAG and open `chipscope/project1_top.cpj` in ChipScope Analyzer.
4. With VIO `ASYNC_OUT[1]` low, pulse `ASYNC_OUT[0]` high then low to reset. Reset only once, because it clears the cache's valid bits.
5. Arm the ILA on the rising edge of `cpu_cs` (`TRIG0[0]`), then pulse `ASYNC_OUT[1]` to send one request. Wait for `cpu_rdy`, and repeat for all eight tests.
