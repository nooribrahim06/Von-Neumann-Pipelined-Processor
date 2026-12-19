# Von Neumann Pipelined Processor

A 32-bit, 6-stage pipelined RISC processor written in VHDL. It has a single shared memory for
instructions and data (Von Neumann), full hazard handling, static or dynamic branch prediction,
and software and hardware interrupts. It was built for the Computer Architecture course project
(Team 6, Cairo University, Faculty of Engineering) and targets the Intel Cyclone V
(5CSEMA5F31C6) at 50 MHz.

![Processor datapath](Processor.svg)

## Highlights

- **6 pipeline stages:** IF → ID → EX1 → EX2 → MEM → WB.
- **One 4K × 32-bit RAM** shared by fetch and the memory stage. It reads on the falling edge
  and writes on the rising edge, so every access gets its data in the same cycle.
- **8 general-purpose 32-bit registers** (R0–R7), a 12-bit-addressed PC and SP
  (SP starts at 4095), and a CCR with the C, N and Z flags.
- **29 instructions:** ALU, shifts, memory, stack, branches, CALL/RET and interrupts.
  Instructions with an immediate or offset take a second memory word.
- **Forwarding** into EX1 from EX1/EX2, EX2/MEM and MEM/WB. Only load-use cases stall.
- **Branch prediction**, chosen by the `DYNAMIC_BP` generic:
  - `false` (default): static not-taken. Branches are resolved in EX2.
  - `true`: a 2-bit counter for JZ/JN/JC. JMP and CALL are always predicted taken.
- **Interrupts:**
  - `INT 0` / `INT 1`: vectors at M[2] and M[3].
  - Hardware interrupt on `INTR.IN`: vector at M[1]. The pipeline is drained first,
    then the return address and flags are pushed.
  - `RTI` restores both the PC and the flags.
- **Reset:** the PC is loaded from M[0].

## Pipeline

| Stage | What it does |
|---|---|
| **IF** | Reads the instruction at PC from the RAM and chooses the next PC. |
| **ID** | Decodes, reads the register file and builds the ALU operands. Makes the branch prediction (dynamic mode). |
| **EX1** | Forwarding MUXes, the ALU and the flags (CCR). Selects the result (ALU, `IN.PORT`, immediate, register). |
| **EX2** | Branch decision and LDD/STD address calculation. INT, RET, RTI and HLT are handled here. |
| **MEM** | RAM read/write for LDD, STD, PUSH, POP, CALL, RET, INT and RTI. Updates SP and writes `OUT.PORT`. |
| **WB** | Writes the register file. |

## Hazard Handling

| Hazard | Solution |
|---|---|
| Fetch and MEM need the RAM in the same cycle | MEM has priority. The PC is held and a bubble goes into IF/ID. |
| Read after write | Forwarding to EX1. The register file is written on the falling edge, so ID reads the new value. |
| Load-use (POP/LDD followed by a user of the loaded register) | The forwarding unit detects it and the hazard unit stalls ID until the value can be forwarded from MEM/WB. |
| SWAP (two writes, one write port) | Issued as two MOV operations from ID. |
| Taken or mispredicted branch | IF/ID, ID/EX1 and EX1/EX2 are flushed and the PC is redirected. |
| RET / RTI | The PC is loaded from the stack word popped in MEM. |
| INT / hardware interrupt | Vector read, then the return address and flags are pushed. A hardware interrupt drains the pipeline first. |
| HLT | The processor freezes after older instructions finish. Only reset continues it. |

All stalls, flushes and PC choices are made by one state machine, the
[Hazard Unit](RTL/Components/Logic%20Units/Hazard_Unit.vhd).

## Instruction Set

Each instruction word is 32 bits:
`31:27 opcode | 26:24 Rdst | 23:21 Rsrc1 | 20:18 Rsrc2 | 16 index (INT)`.
The immediate or offset is in bits 15:0 of the next word.

| Group | Instructions |
|---|---|
| No operand | `NOP` `HLT` `SETC` |
| One operand | `NOT` `INC` `OUT` `IN` |
| Two / three operands | `MOV` `SWAP` `ADD` `SUB` `AND` `CMP` |
| Immediate | `IADD` `LDM` `SHL` `SHR` |
| Memory | `PUSH` `POP` `LDD Rdst, off(Rsrc)` `STD Rsrc1, off(Rsrc2)` |
| Branch / call | `JZ` `JN` `JC` `JMP` `CALL` `RET` |
| Interrupt | `INT 0` `INT 1` `RTI` |

## How to Run

1. **Assemble** a program (writes `.mem` for ModelSim and `.mif` for Quartus):

   ```
   python assembler.py Tests/OneOperand.asm -o OneOperand
   ```

2. **Simulate** in ModelSim, from the repository root, with the script (compiles everything,
   loads the program, adds waveforms and runs):

   ```tcl
   do Tests/run.do OneOperand.mem                 ;# 2000 ns, static prediction
   do Tests/run.do OneOperand.mem 5000 dynamic    ;# 5000 ns, dynamic prediction
   ```

   or by hand:

   ```tcl
   vlib work
   vcom -2008 RTL/Packages/cpu_pkg.vhd RTL/Packages/pipeline.vhd {*}[lsort [glob RTL/Components/*/*.vhd RTL/Memory/*.vhd RTL/Registers/*.vhd]] {*}[lsort [glob RTL/Stages/*.vhd]] RTL/Processor/processor.vhd tb/tb_processor.vhd
   vsim work.tb_processor
   mem load -format hex -infile OneOperand.mem /tb_processor/dut/mem_u/ram/mem
   run 2000ns
   ```

   Use `vsim -gDYNAMIC_BP=true work.tb_processor` for dynamic branch prediction.
