# Processor microarchitecture and RTL implementation

[Project overview](../README.md) · [Full datapath](../Processor.svg) · [Top-level VHDL](Processor/processor.vhd) · [Run a simulation](../README.md#how-to-run)

The RTL implements a 32-bit RISC processor with six pipeline stages and a shared 4K × 32-bit instruction and data memory.
Five pipeline registers carry operands, results and control signals between stages.
The hazard unit controls the program counter and determines which pipeline registers advance, hold their contents or receive a bubble on each clock cycle.

## Contents

1. [Datapath and pipeline registers](#datapath-and-pipeline-registers)
2. [From instruction bits to control signals](#from-instruction-bits-to-control-signals)
3. [Memory and clock timing](#memory-and-clock-timing)
4. [Load-to-store dependency timing](#load-to-store-dependency-timing)
5. [Forwarding unit](#forwarding-unit)
6. [Hazard priority](#hazard-priority)
7. [Flags and branch prediction](#flags-and-branch-prediction)
8. [Stack, calls and interrupts](#stack-calls-and-interrupts)
9. [What to watch in simulation](#what-to-watch-in-simulation)

## Datapath and pipeline registers

[processor.vhd](Processor/processor.vhd) connects six stages, five pipeline registers and a single memory unit.
The diagram follows the main data paths. The [full schematic](../Processor.svg) includes the control wiring.

```mermaid
flowchart LR
    IF[IF] -->|IF/ID| ID[ID]
    ID -->|ID/EX1| E1[EX1]
    E1 -->|EX1/EX2| E2[EX2]
    E2 -->|EX2/MEM| MEM[MEM]
    MEM -->|MEM/WB| WB[WB]
    WB -->|Register write| ID
    RAM[(4096 x 32 RAM)] -->|Instruction| IF
    RAM -->|Immediate| ID
    MEM <-->|Data and stack| RAM
    E2 -.->|Branch resolution| BP[Predictor]
    BP -.->|Corrected target| IF
```

| Stage | Work performed | What crosses the next boundary |
|---|---|---|
| [IF](Stages/fetch_stage.vhd) | Selects the next PC and extracts the instruction | **IF/ID** · 12-bit PC and 16-bit header |
| [ID](Stages/decode_stage.vhd) | Reads two of eight 32-bit registers and combines the header with control signals | **ID/EX1** · operands, register IDs, immediate, PC, prediction and controls |
| [EX1](Stages/ex1_stage.vhd) | Forwards operands, runs the ALU and selects a result | **EX1/EX2** · result, forwarded base, extended immediate, flags and pending controls |
| [EX2](Stages/ex2_stage.vhd) | Tests a branch condition and computes the effective address | **EX2/MEM** · address, data, PC, destination and memory/write-back controls |
| [MEM](Stages/mem_stage.vhd) | Accesses RAM, updates SP and the output port, and selects load data | **MEM/WB** · final value, destination and write enable |
| [WB](Stages/wb_stage.vhd) | Drives the register file's write port | The updated register becomes visible to decode |

The [record definitions](Packages/pipeline.vhd) describe what each boundary carries.
The [registers](Registers/registers.vhd) apply the same rule on every rising edge.
A **flush** loads the boundary's bubble value, a **stall** preserves its contents, and otherwise the next record advances.
Flush takes priority. Holding one boundary while flushing the next lets older instructions finish without issuing the waiting instruction twice.

## From instruction bits to control signals

The [assembler](../assembler.py) puts the header in the upper half of a 32-bit word.
Decode numbers the extracted header from bit 15 down to bit 0.

| Header bits | 15–11 | 10–8 | 7–5 | 4–2 | 1 | 0 |
|---|---|---|---|---|---|---|
| Field | Opcode | Destination | Source 1 | Source 2 | Unused | INT index |

For a two-word instruction, IF reads the next word while ID decodes the header.
ID takes bits 15–0 of that word and records **the PC of the second word**.
The assembler leaves its upper half zero, so the header entering IF/ID decodes as a NOP.
EX1 [sign-extends](Components/ALU/Sign_Ext.vhd) the immediate to 32 bits.

The [control unit](Components/Logic%20Units/Control_Unit.vhd) starts with zeroed outputs and sets the fields each opcode needs.
Decode unpacks four control groups using the [package constants](Packages/cpu_pkg.vhd). Each stage passes the remaining controls along with the instruction.

<details>
<summary>Compare the control paths for ADD, CMP, LDD and STD</summary>

| Instruction | EX1 | EX2 | MEM | Register write |
|---|---|---|---|---|
| ADD | Add both sources and update flags | Pass result | Select result | Yes |
| CMP | Subtract and update flags | Pass through | No RAM access | No |
| LDD | Extend offset and forward base | Add base and offset | Select RAM data | Yes |
| STD | Select source 1 as store data and forward source 2 | Add base and offset | Write source 1 to RAM | No |

The signal name `wb_data` also appears on stores and output operations. It carries a value through the pipeline.
Only `wb_en` authorizes a register write. For example, `IN` selects `in_port` in EX1, while `OUT` captures the forwarded value in MEM on a rising edge.

</details>

## Memory and clock timing

The [memory unit](Memory/memory_unit.vhd) selects one 12-bit word address.
Vector reads select addresses 0–3 explicitly. Under normal addressing, a data or stack access takes priority over the fetch PC.
For `LDD` and `STD`, the [EX2 adder](Components/ALU/EX2_ALU.vhd) adds the forwarded base to the extended offset.
Only the low 12 bits reach RAM.

| Clock edge | Operations |
|---|---|
| Falling | [RAM](Memory/mem.vhd) registers the selected read word. The [register file](Registers/register_file.vhd) accepts an enabled WB write. |
| Rising | RAM commits an enabled write. Pipeline registers, PC, SP and the output register take their enabled updates. |

Register reads are asynchronous. A value written on the falling edge can reach ID/EX1 at the next rising edge.
This detail determines exactly how the following dependency resolves.

## Load-to-store dependency timing

In this sequence from [Memory.asm](../Tests/Memory.asm), the store uses the load destination as its base register.

```asm
LDD R4, 50(R0)
STD R3, 0(R4)
```

The store stalls in ID for two cycles. A data dependency causes the first stall, and a conflict over the RAM port causes the second.
With hexadecimal `R0 = 600` and `M[650] = 7F5`, the load reads address `650`.
The store must eventually write `R3` to address `7F5`. Assume the pipeline starts this pair with no older conflicts.

| Cycle | LDD | STD | RAM access | Key event |
|---|---|---|---|---|
| 1 | IF | — | Load header | Fetch starts the pair |
| 2 | ID | — | Offset 50 | Decode captures the offset |
| 3 | EX1 | IF | Store header | The load forwards its base toward EX2 |
| 4 | EX2 | ID | Store offset | `forward_stall = 1` because R4 is pending |
| 5 | MEM | ID | Data at 650 | `forward_stall = 0`, but `mem_use` and `has_imm` hold ID |
| 6 | WB | ID | Store offset | WB writes R4 on the falling edge. ID reads 7F5 |
| 7 | — | EX1 | Fetch | Source 2 comes from ID/EX1, with `fwd2_sel = 00` |
| 8 | — | EX2 | Fetch | The address adder computes 7F5 + 0 |
| 9 | — | MEM | Write at 7F5 | RAM receives the value of R3 |

In cycles 4 and 5, the controller holds the PC and IF/ID and flushes ID/EX1.
The store gets another chance to read its offset while the load keeps moving.
A one-word consumer can leave ID during the load's MEM cycle and use MEM/WB forwarding in EX1.

## Forwarding unit

The [forwarding unit](Components/Logic%20Units/Forwarding_Unit.vhd) checks both EX1 source IDs independently.
For ordinary operations, the newest matching destination with `wb_en = 1` wins.

| Priority | Selector | Source |
|---|---|---|
| 1 | `01` | EX1/EX2 result |
| 2 | `10` | EX2/MEM result |
| 3 | `11` | MEM/WB final value |
| Fallback | `00` | Operand captured in ID/EX1 |

A separate check compares **both encoded source fields in ID** with destinations of `memtoreg` operations in EX1 and EX2.
It can request a stall even when a matching field is unused by the opcode.

### How a swap preserves both old values

Suppose `R6 = A` and `R1 = B` before `SWAP R6,R1`, as an illustration of the instruction in [TwoOperand.asm](../Tests/TwoOperand.asm).

1. With `swp_hz = 0`, decode issues **R6 ← R1** and holds the header for another cycle.
2. With `swp_hz = 1`, decode exchanges the destination and source 1 fields and issues **R1 ← R6**.

Ordinary forwarding would give the second move the new R6 value, B. Both registers would end up holding B.
For the second move, the source 1 selector skips the newest match and looks for an older matching producer before falling back to the captured operand.
This preserves A even when an earlier instruction has recently produced it.

## Hazard priority

The [hazard unit](Components/Logic%20Units/Hazard_Unit.vhd) coordinates PC selection, RAM addressing, stalls and flushes.
In `S_NORMAL` and `S_HWINT_DRAIN`, it evaluates these conditions in order. The first applicable row determines the action.

| Order | Condition | Action |
|---|---|---|
| 1 | INT in EX2 | If MEM owns RAM, hold IF/ID through EX1/EX2 and bubble EX2/MEM. Otherwise read the vector and flush younger work. |
| 2 | HLT | Hold PC, flush younger work and enter `S_HALTED` until reset. |
| 3 | RET or RTI | Flush younger work and wait for the stack read. |
| 4 | Branch redirect | Load the corrected PC and flush IF/ID, ID/EX1 and EX1/EX2. |
| 5 | Load dependency or blocked immediate | Hold PC and IF/ID. Insert a bubble into ID/EX1. |
| 6 | SWAP | Sequence the two moves, accounting for a pending drain or RAM conflict on the second move. |
| 7 | Hardware interrupt drain | Hold PC and flush IF/ID while older work advances. |
| 8 | MEM owns RAM | Hold PC and insert a bubble into IF/ID. The current decode can advance. |
| 9 | Taken prediction | Load the target from RAM and assert `predict_used`. |
| 10 | Ordinary fetch | Increment PC. |

The difference between rows 5 and 8 matters. A one-word instruction already has its operands in decode.
A two-word instruction still needs the shared read port. Flushing IF/ID in that case would lose its header.

## Flags and branch prediction

The [EX1 ALU](Components/ALU/EX1_ALU.vhd) produces flags and a per-bit write mask.
Arithmetic, compare and left shift update C, N and Z. NOT, AND and logical right shift update N and Z while preserving C.
Shift counts use the low five bits of the second operand. `SETC` sets carry directly.

The [CCR](Registers/CCR.vhd) exposes its computed next value to EX1/EX2.
A stalled or flushed EX1 result cannot change the flags through the ALU or `SETC`.
A taken conditional branch clears the flag it tested. Restoring flags from `RTI` takes precedence over both operations.

### Predict in ID, resolve in EX2

With `DYNAMIC_BP = false`, fetch continues sequentially and every taken branch redirects in EX2.
With `DYNAMIC_BP = true`, the [predictor](Components/Logic%20Units/Branch_Prediction_Unit.vhd) predicts `JMP` and `CALL` taken.
All conditional branches share one two-bit state that starts at weakly not taken. Only resolved `JZ`, `JN` and `JC` update it.

```mermaid
stateDiagram-v2
    direction LR
    state "00 Strong NT" as SNT
    state "01 Weak NT" as WNT
    state "10 Weak T" as WT
    state "11 Strong T" as ST
    [*] --> WNT
    SNT --> SNT : NT
    SNT --> WNT : T
    WNT --> SNT : NT
    WNT --> ST : T
    ST --> ST : T
    ST --> WT : NT
    WT --> ST : T
    WT --> SNT : NT
```

**T** means taken and **NT** means not taken. From either weak state, the next outcome selects the corresponding strong state.
For example, a taken branch immediately after reset moves the predictor from `01` to `11`.

Decode records `predict_used`, so EX2 can compare the actual outcome with the path fetch actually followed.
A mismatch selects the immediate target for a taken branch or the saved PC plus one for fall-through.
Because the saved PC points at the target word, adding one skips both words of the branch.

## Stack, calls and interrupts

The [stack pointer](Registers/sp_reg.vhd) resets to `FFF`. A push writes at SP and decrements it.
A pop reads at SP + 1 and increments SP. Calls and interrupts use the same stack port as ordinary data.

| Operation | Saved bits 14–12 | Saved bits 11–0 |
|---|---|---|
| CALL | Zero | Address after the target word |
| INT | C, N, Z | Address after the INT header |
| Hardware interrupt | C, N, Z | Fetch PC held at the end of the drain |

For these saved control words, bits 31–15 are zero. `RET` restores the PC, while `RTI` also restores the three flags from the same RAM read in `S_RET_MEM`.

### Four vector entries

- **Reset** enters `S_RST_LOAD`, flushes all five boundaries and loads the PC from `M[0]`.
- **INT 0 and INT 1** select `M[2]` and `M[3]` in EX2. The next state, `S_INT_MEM`, holds the handler PC while MEM pushes the return word.
- **Hardware interrupt** uses `M[1]`. A rising edge on `intr_in` can set a pending bit while the controller finishes other work.

### Hardware interrupt entry

```mermaid
flowchart LR
    A[Request in normal execution] --> B[Drain pipeline]
    B -->|Dependency stall| B
    B -->|Older work clears| C[S_HWINT_PUSH]
    C -->|Save PC and flags| D[S_HWINT_VEC]
    D -->|Load handler PC| E[S_NORMAL]
```

During a normal drain, fetch stops admitting instructions. The counter progresses from 3 through 0.
A load-use stall pauses it. A branch redirect flushes younger work and sets the counter to 0, leaving a cycle for the resolving instruction to reach MEM.
If a request is pending as `S_INT_MEM` or `S_RET_MEM` finishes, the controller can go straight to the hardware push.
The push and vector read occupy separate cycles on the shared RAM port.

## What to watch in simulation

Follow the [ModelSim instructions](../README.md#how-to-run). The [run script](../Tests/run.do) adds PC, SP, CCR, the register file and hazard state to the waveform.
Add the signals below under `/tb_processor/dut` to follow individual decisions.

| Program | Signals to add | What to look for |
|---|---|---|
| [Memory.asm](../Tests/Memory.asm) | `forward_stall`, `ex1_c`, `ex2_mem_q.mem_use`, `mem_u/address` | The two waits before the dependent store |
| [TwoOperand.asm](../Tests/TwoOperand.asm) | `swp_hz`, `id_ex1_q.swp_hz`, `fwd1_sel` | The second move bypasses the first move's result |
| [BranchPrediction.asm](../Tests/BranchPrediction.asm) | `predict_taken`, `predict_used`, `jmp_result`, `bp_redirect` | Compare the same loops in static and dynamic modes |
| [Interrupts.asm](../Tests/Interrupts.asm) | `hz_u/drain_cnt`, `hwint_hz`, `mem_u/write_data`, `ccr_restore` | Pulse the interrupt input and follow the saved word through RTI |

The [testbench](../tb/tb_processor.vhd) defaults to a constant input of `12345678` and no hardware interrupt.
For programs that use `IN`, drive `inp` with the values in the assembly comments as each `IN` reaches EX1.
To exercise hardware entry, pulse `intr` for one clock while the processor is running.

<details>
<summary>Reproduce the timing trace in ModelSim without external inputs</summary>

Save this isolated example as <code>trace.asm</code> in the repository root.
The four NOPs let the setup instructions finish before cycle 1 of the [load-to-store timing table](#load-to-store-dependency-timing).

```asm
.ORG 0
200
.ORG 200
LDM R0,600
LDM R3,1234
NOP
NOP
NOP
NOP
LDD R4,50(R0)
STD R3,0(R4)
HLT
.ORG 650
7F5
```

Run `python assembler.py trace.asm` in a terminal, then `do Tests/run.do trace.mem 250` in ModelSim.
Start at fetch PC `208`. Watch `fetch_pc` stay at `20B` while `mem_u/address` changes from `20B` to `650` and back to `20B`.
At cycle 9, look for `mem_u/wr = 1` with address `7F5` and write data `00001234`.

</details>
