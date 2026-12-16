# Normal Control Unit — `cu_normal.vhd`

## 1. Overview

The Normal Control Unit is a centralized combinational instruction decoder located in the Instruction Decode (ID) stage of the processor.

Its main responsibility is to translate the instruction opcode into the control signals required by the different pipeline stages.

The control unit does not execute instructions itself. Instead, it tells the datapath what operations to perform, which data paths to select, and which components to enable.

It generates control signals for all 29 defined instruction opcodes.

## 2. Position in the Pipeline

The processor consists of six pipeline stages:

```text
IF → ID → EX1 → EX2 → MEM → WB
      │
      └── Normal Control Unit
```

All instruction control signals are generated during the ID stage and are propagated alongside the instruction's data through the pipeline registers.

```text
           IF/ID Register
                 │
        Opcode + INT Index
                 │
         Normal Control Unit
                 │
    ┌──────┬─────┼─────┬──────┐
    │      │     │     │      │
   EX1    EX2   MEM    WB    SWP
    │      │     │     │      │
    └──────┴─────┴─────┘    Hazard
            │                Unit
      ID/EX1 Register
```

Each control group is consumed when its corresponding instruction reaches the appropriate pipeline stage.

## 3. Entity Interface

### Inputs

| Signal | Size | Description |
|---|---:|---|
| `opcode` | 5 bits | Instruction opcode extracted from `instruction(31 downto 27)` |
| `index_in` | 1 bit | Interrupt index extracted from `instruction(16)` |

The control unit does not require register addresses, register values, immediate values, flags, a clock, or a reset signal.

### Outputs

| Signal | Type | Destination |
|---|---|---|
| `ex1_c` | `ex1_ctrl_t` | Execute-1 stage |
| `ex2_c` | `ex2_ctrl_t` | Execute-2 stage |
| `mem_c` | `mem_ctrl_t` | Memory stage |
| `wb_c` | `wb_ctrl_t` | Write-Back stage |
| `swp` | `std_logic` | Hazard Unit |

All control group types, bit positions, and encoding constants are defined in `cpu_pkg`.

## 4. Internal Implementation

The control unit is implemented using a single combinational process:

```vhdl
process(opcode, index_in)
```

Whenever either input changes, the process reevaluates the control outputs.

### Step 1 — Assign Default Values

Before decoding any instruction, all control groups are initialized to their NOP values.

```vhdl
ex1_c <= EX1_NOP;
ex2_c <= EX2_NOP;
mem_c <= MEM_NOP;
wb_c  <= WB_NOP;
swp   <= '0';
```

These defaults ensure that unnecessary operations remain disabled unless explicitly required by an instruction.

They also prevent:

- Unintended register writes.
- Unintended memory writes.
- Unintended control-flow changes.
- Inferred latches caused by incomplete assignments.

### Step 2 — Decode the Opcode

A `case` statement identifies the instruction.

```vhdl
case opcode is
    when OP_ADD =>
        ...
    when OP_SUB =>
        ...
    when OP_LDD =>
        ...
    when others =>
        null;
end case;
```

Each case overrides only the control signals required by that instruction. All remaining signals retain their default values.

### Step 3 — Release Control Signals

The generated control signals are passed to the pipeline registers and used by the appropriate stages.

The control unit itself contains no storage elements, counters, or finite state machines.

## 5. Control Signal Groups

### 5.1 Execute-1 Controls (`ex1_c`)

These signals configure the ALU, operand selection, and result selection.

| Signal | Responsibility |
|---|---|
| `EX1_ALU_OP` | Selects the ALU operation |
| `EX1_WB_SEL` | Selects the result or data path |
| `EX1_HAS_IMM` | Indicates that the instruction uses an immediate value or offset |
| `EX1_INC` | Enables the increment operation |
| `EX1_SETC` | Requests setting the carry flag |

The ALU operation is selected using the constants defined in `cpu_pkg`, such as `ALU_ADD`, `ALU_SUB`, and `ALU_AND`.

### 5.2 Execute-2 Controls (`ex2_c`)

These signals configure branch decision logic and provide the software interrupt index.

| Signal | Responsibility |
|---|---|
| `EX2_JTYPE` | Selects the conditional jump type |
| `EX2_JMP_CALL` | Indicates an unconditional jump or call |
| `EX2_INDEX` | Carries the software interrupt index |

The conditional jump types are:

| Constant | Condition |
|---|---|
| `J_Z` | Zero flag |
| `J_N` | Negative flag |
| `J_C` | Carry flag |

The actual branch decision is performed in EX2, not inside the control unit.

The EX2 datapath is also responsible for effective memory address calculation for `LDD` and `STD`.

### 5.3 Memory Controls (`mem_c`)

These signals control memory operations, stack operations, and special processor operations.

| Signal | Responsibility |
|---|---|
| `MEM_USE` | Indicates that the instruction requires memory access |
| `MEM_WRITE` | Enables memory writing |
| `MEM_TO_REG` | Selects memory data as the register write-back result |
| `MEM_OP` | Identifies normal addressed memory operations such as `LDD` and `STD` |
| `MEM_STACK` | Selects the stack operation |
| `MEM_PCSTORE` | Selects the return address for stack storage |
| `MEM_RET` | Indicates a return operation |
| `MEM_INT` | Indicates a software interrupt |
| `MEM_RTI` | Indicates a return from interrupt |
| `MEM_OUT` | Enables output port updating |
| `MEM_HLT` | Requests processor halt |

Stack operations are selected using `STACK_PUSH` and `STACK_POP`.

### 5.4 Write-Back Controls (`wb_c`)

| Signal | Responsibility |
|---|---|
| `WB_EN` | Enables writing to the register file |

When `WB_EN = '1'`, the instruction is allowed to update its destination register in the WB stage.

Instructions such as `CMP`, `STD`, `PUSH`, and branches do not enable register write-back.

### 5.5 Hazard Unit Control (`swp`)

The `swp` signal identifies a `SWAP` instruction.

```vhdl
swp <= '1';
```

It notifies the Hazard Unit that additional instruction sequencing is required.

For all other instructions, `swp` remains zero.

## 6. Instruction Decoding Reference

The following tables show the controls explicitly assigned by each opcode. Signals not mentioned retain their NOP defaults.

### One-Operand Instructions

| Opcode | Instruction | Active Controls |
|---|---|---|
| `00000` | NOP | None |
| `00001` | HLT | `MEM_HLT` |
| `00010` | SETC | `EX1_SETC` |
| `00011` | NOT | `ALU_NOT`, `WB_EN` |
| `00100` | INC | `ALU_ADD`, `EX1_INC`, `WB_EN` |
| `00101` | OUT | `WB_SEL_REG`, `MEM_OUT` |
| `00110` | IN | `WB_SEL_IN`, `WB_EN` |

### Arithmetic, Logical and Data Transfer Instructions

| Opcode | Instruction | Active Controls |
|---|---|---|
| `01000` | ADD | `ALU_ADD`, `WB_EN` |
| `01001` | SUB | `ALU_SUB`, `WB_EN` |
| `01010` | AND | `ALU_AND`, `WB_EN` |
| `01011` | IADD | `ALU_ADD`, `EX1_HAS_IMM`, `WB_EN` |
| `01100` | CMP | `ALU_SUB` |
| `01101` | LDM | `WB_SEL_IMM`, `EX1_HAS_IMM`, `WB_EN` |
| `01110` | SHR | `ALU_SHR`, `EX1_HAS_IMM`, `WB_EN` |
| `01111` | SHL | `ALU_SHL`, `EX1_HAS_IMM`, `WB_EN` |
| `10000` | MOV | `WB_SEL_REG`, `WB_EN` |
| `10001` | SWAP | `WB_SEL_REG`, `WB_EN`, `SWP` |

### Memory Instructions

| Opcode | Instruction | Active Controls |
|---|---|---|
| `10100` | PUSH | `WB_SEL_REG`, `STACK_PUSH`, `MEM_WRITE`, `MEM_USE` |
| `10101` | POP | `STACK_POP`, `MEM_TO_REG`, `MEM_USE`, `WB_EN` |
| `10110` | LDD | `WB_SEL_REG`, `EX1_HAS_IMM`, `MEM_OP`, `MEM_TO_REG`, `MEM_USE`, `WB_EN` |
| `10111` | STD | `WB_SEL_REG`, `EX1_HAS_IMM`, `MEM_OP`, `MEM_WRITE`, `MEM_USE` |

### Branch and Change-of-Control Instructions

| Opcode | Instruction | Active Controls |
|---|---|---|
| `11000` | JZ | `EX1_HAS_IMM`, `J_Z` |
| `11001` | JN | `EX1_HAS_IMM`, `J_N` |
| `11010` | JC | `EX1_HAS_IMM`, `J_C` |
| `11011` | JMP | `EX1_HAS_IMM`, `EX2_JMP_CALL` |
| `11100` | CALL | `EX1_HAS_IMM`, `EX2_JMP_CALL`, `MEM_PCSTORE`, `STACK_PUSH`, `MEM_WRITE`, `MEM_USE` |
| `11101` | RET | `MEM_RET`, `STACK_POP`, `MEM_USE` |
| `11110` | INT | `EX2_INDEX`, `MEM_INT`, `MEM_PCSTORE`, `STACK_PUSH`, `MEM_WRITE`, `MEM_USE` |
| `11111` | RTI | `MEM_RET`, `MEM_RTI`, `STACK_POP`, `MEM_USE` |

Unused opcodes `00111`, `10010`, and `10011` are treated as NOPs by the decoder.

## 7. Instruction Execution Examples

### Example 1 — ADD

```assembly
ADD R1, R2, R3
```

The control unit receives opcode `01000` and generates:

```vhdl
ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
wb_c(WB_EN) <= '1';
```

| Stage | Operation |
|---|---|
| IF | Fetch the instruction |
| ID | Decode the instruction and read R2 and R3 |
| EX1 | Calculate R2 + R3 and update the appropriate flags |
| EX2 | Pass the result |
| MEM | Pass the result without requesting data memory |
| WB | Write the result into R1 |

### Example 2 — CMP

```assembly
CMP R1, R2
```

The control unit selects `ALU_SUB` but does not enable `WB_EN`.

The ALU performs the subtraction to update the condition flags, while the arithmetic result is discarded.

This allows CMP and SUB to reuse the same ALU hardware.

### Example 3 — LDD

```assembly
LDD R1, 5(R2)
```

Expected operation:

```text
R1 ← Memory[R2 + 5]
```

| Stage | Operation |
|---|---|
| IF | Fetch instruction |
| ID | Decode instruction, read R2 and extract offset |
| EX1 | Route the required operands and offset |
| EX2 | Calculate the effective address R2 + 5 |
| MEM | Request memory data |
| WB | Write the returned memory data into R1 |

The memory access and pipeline timing must account for synchronous RAM.

### Example 4 — JZ

```assembly
JZ 100
```

The control unit generates:

```vhdl
ex1_c(EX1_HAS_IMM) <= '1';
ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_Z;
```

The control unit identifies the jump type but does not check the Zero flag itself.

When the instruction reaches EX2, the branch logic evaluates the flag, determines whether the jump should occur, and handles the required PC redirection and flag clearing according to the ISA.

Any required pipeline flushing is handled externally.

## 8. Special Instructions

### SWAP

```assembly
SWAP R1, R2
```

The intended implementation divides SWAP into two internal MOV-like operations.

```text
First operation:  R1 ← Original R2
Second operation: R2 ← Original R1
```

The control unit generates normal MOV controls and additionally activates `swp`.

The Hazard Unit controls `SWP_HZ`, which selects the register addresses through the ID-stage multiplexers.

| `SWP_HZ` | Source | Destination |
|---|---|---|
| `0` | Rsrc1 | Rdst |
| `1` | Rdst | Rsrc1 |

Both original register values must be preserved until they have been consumed by the two operations. Register-address swapping alone is not sufficient if the original value is overwritten or replaced by forwarding.

The Hazard Unit and datapath are responsible for ensuring correct sequencing.

### CALL and RET

CALL combines an unconditional jump with a stack push.

RET performs a stack pop and restores the return address into the PC.

The control unit provides the required control signals, while the datapath handles the actual PC and SP updates.

### INT and RTI

INT performs a software interrupt using the supplied one-bit interrupt index.

The ISA defines the interrupt handler address as:

```text
PC ← Memory[index + 2]
```

The processor must preserve the return address and condition flags.

RTI restores the PC and the preserved flags.

The control unit identifies these operations, but their sequencing and state preservation are implemented externally.

