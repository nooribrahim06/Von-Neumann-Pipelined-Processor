# Team 6 — Control Unit Optimization: V1 to V2

## 1. Objective and design changes

V2 reassigns the 5-bit instruction opcodes to simplify the centralized combinational Control Unit (CU). The original instruction semantics, register fields, datapath, six pipeline stages, all 20 named control signals (25 bits), and the control signal encodings remain unchanged. NOP remains `00000`; reserved opcodes generate all-zero controls.

The search used simulated annealing to group instructions with similar control words at nearby binary opcodes, followed by SOP/POS Boolean minimization and pairwise-swap hill climbing. The objective was the total number of opcode literal occurrences, not FPGA area. The selected mapping is `V2_01`, tested using both VHDL CASE and Boolean implementations.

## 2. Opcode reassignment

| Instruction | V1 opcode | V2 opcode |
|---|---|---|
| NOP | `00000` | `00000` |
| HLT | `00001` | `00001` |
| SETC | `00010` | `00111` |
| NOT | `00011` | `01111` |
| INC | `00100` | `11101` |
| OUT | `00101` | `10000` |
| IN | `00110` | `11111` |
| ADD | `01000` | `00100` |
| SUB | `01001` | `01101` |
| AND | `01010` | `00110` |
| IADD | `01011` | `11100` |
| CMP | `01100` | `00101` |
| LDM | `01101` | `11110` |
| SHR | `01110` | `01110` |
| SHL | `01111` | `01100` |
| MOV | `10000` | `10100` |
| SWAP | `10001` | `10110` |
| PUSH | `10100` | `10010` |
| POP | `10101` | `00010` |
| LDD | `10110` | `01010` |
| STD | `10111` | `11010` |
| JZ | `11000` | `01001` |
| JN | `11001` | `11000` |
| JC | `11010` | `01000` |
| JMP | `11011` | `11001` |
| CALL | `11100` | `11011` |
| RET | `11101` | `01011` |
| INT | `11110` | `10011` |
| RTI | `11111` | `00011` |
| Reserved | `00111`, `10010`, `10011` | `10001`, `10101`, `10111` |

## 3. Control logic changes

The following are the actual equations from the V1 and V2 Boolean decoder files. `o4`–`o0` denote opcode bits (MSB to LSB); `~` means NOT, `&` means AND, and `+` means OR. Parentheses indicate evaluation order. Counts measure opcode literal occurrences, not gates, LUTs or ALMs. Positive savings are attributable to the complete opcode arrangement, not to individual instruction moves in isolation.

| Control bit | V1 equation | V2 equation | Literals V1 → V2 |
|---|---|---|---:|
| `SETC` | `o1 & ~o0 & ~o2 & ~o3 & ~o4` | `o0 & o1 & o2 & ~o3 & ~o4` | 5 → 5 |
| `wb_sel[1]` | `o2 & ~o4 & (o1 + o3) & (o0 + ~o3) & (~o0 + ~o1)` | `o1 & o2 & o3 & o4` | 8 → 4 |
| `wb_sel[0]` | `(o0 + o4) & (o2 + o4) & (o2 + ~o1) & (o4 + ~o1) & (~o3 + ~o4) & (o1 + ~o0 + ~o2 + ~o4)` | `~o0 & (o3 + o4) & (o1 + ~o3) & (o4 + ~o2)` | 14 → 7 |
| `ALUOp[2]` | `o1 & o3 & ~o4 & (o2 + ~o0)` | `o2 & ~o0 & ~o4 & (o1 + o3)` | 5 → 5 |
| `ALUOp[1]` | `~o4 & (o2 + o3) & (o0 + ~o1) & (o3 + ~o0) & (o1 + ~o0 + ~o2)` | `o2 & ~o1 & (o3 + ~o4)` | 10 → 4 |
| `ALUOp[0]` | `~o4 & (o0 + o2) & (o0 + o3) & (o1 + o3) & (~o0 + ~o2) & (o2 + ~o1 + ~o3)` | `o2 & ~o4 & (o0 + o1) & (o3 + ~o1)` | 12 → 6 |
| `INC` | `o2 & ~o0 & ~o1 & ~o3 & ~o4` | `o0 & o2 & o3 & o4 & ~o1` | 5 → 5 |
| `has_imm` | `(o3 & o4 & ~o2) + (o0 & o1 & o3 & ~o4) + (o0 & o2 & o3 & ~o4) + (o1 & o2 & o3 & ~o4) + (o1 & o2 & o4 & ~o3) + (o3 & o4 & ~o0 & ~o1)` | `o3 & (~o0 + ~o2) & (o4 + ~o0 + ~o1)` | 23 → 6 |
| `INT` | `o1 & o2 & o3 & o4 & ~o0` | `o0 & o1 & o4 & ~o2 & ~o3` | 5 → 5 |
| `JType[1]` | `o3 & o4 & ~o2 & (o0 + o1) & (~o0 + ~o1)` | `o3 & ~o0 & ~o1 & ~o2` | 7 → 4 |
| `JType[0]` | `o3 & o4 & ~o0 & ~o2` | `o3 & ~o1 & ~o2 & ~o4` | 4 → 4 |
| `index` | `INT & index_in` | `INT & index_in` | Shared INT decode |
| `jmp/call` | `o3 & o4 & (o1 + o2) & (o0 + ~o1) & (~o0 + ~o2)` | `o0 & o3 & o4 & ~o2` | 8 → 4 |
| `PCStore` | `o2 & o3 & o4 & ~o0` | `o0 & o1 & o4 & ~o2` | 4 → 4 |
| `RET` | `o0 & o2 & o3 & o4` | `o0 & o1 & ~o2 & ~o4` | 4 → 4 |
| `RTI` | `o0 & o1 & o2 & o3 & o4` | `o0 & o1 & ~o2 & ~o3 & ~o4` | 5 → 5 |
| `HLT` | `o0 & ~o1 & ~o2 & ~o3 & ~o4` | `o0 & ~o1 & ~o2 & ~o3 & ~o4` | 5 → 5 |
| `OUT` | `o0 & o2 & ~o1 & ~o3 & ~o4` | `o4 & ~o0 & ~o1 & ~o2 & ~o3` | 5 → 5 |
| `StackOp[1]` | `o2 & o4 & (o3 + ~o1)` | `o1 & ~o2 & (o0 + ~o3)` | 4 → 4 |
| `StackOp[0]` | `o0 & o2 & o4 & (o3 + ~o1)` | `o1 & ~o2 & ~o4 & (o0 + ~o3)` | 5 → 5 |
| `MemOp` | `o1 & o2 & o4 & ~o3` | `o1 & o3 & ~o0 & ~o2` | 4 → 4 |
| `MemtoReg` | `o2 & o4 & ~o3 & (o0 + o1) & (~o0 + ~o1)` | `o1 & ~o0 & ~o2 & ~o4` | 7 → 4 |
| `MemWrite` | `o2 & o4 & (o1 + ~o0) & (~o0 + ~o3) & (o0 + o3 + ~o1)` | `o1 & o4 & ~o2` | 9 → 3 |
| `SWP` | `o0 & o4 & ~o1 & ~o2 & ~o3` | `o1 & o2 & o4 & ~o0 & ~o3` | 5 → 5 |
| `wb_en` | `(~o3 + ~o4) & (o0 + o2 + o3 + o4) & (o2 + ~o1 + ~o4) & (o1 + o3 + o4 + ~o0) & (o0 + o1 + ~o2 + ~o3) & (o0 + o1 + ~o2 + ~o4) & (o3 + ~o0 + ~o1 + ~o2)` | `(o2 & o3) + (o2 & ~o0) + (o1 & ~o0 & ~o4)` | 25 → 7 |

The largest improvements arise from grouping instructions sharing write-back, immediate, ALU and memory controls. For example, PUSH, STD, CALL and INT now occupy the pattern `1X01X` (`X` is an irrelevant opcode bit), reducing `MemWrite` to `o4 & ~o2 & o1`. POP and LDD differ in only one bit, simplifying `MemtoReg`.

The original search metric counts the INT opcode decode twice (once for INT and once as the condition for `index`): **193 → 119 literals (38.34% reduction)**. Counting that decode once gives **188 → 114 opcode literals**. The final `index = INT & index_in` gate is unchanged and excluded from these opcode-literal totals. These are representation-level metrics, not proof of minimum hardware.

## 4. FPGA synthesis results

Measured using Quartus Prime Lite 20.1.1, Cyclone V (5CSEMA5F31C6), from the completed control-path experiments:

| Version | Opcode assignment | Transported control bits | Control FFs | CU-only ALMs (CASE) | CU + pipeline ALMs (CASE / Boolean) |
|---|---|---:|---:|---:|---:|
| V1 | Original | 25 | 52 | 14 | 23 / 24 |
| V2 | Optimized | 25 | 52 | 14 | 23 / 24 |
| V3 | Original, reduced controls | 21 | 42 | Not measured | 22 / 22 |
| V4 | Re-optimized, reduced controls | 21 | 42 | Not measured | 22 / 22 |

**Why V1 and V2 have equal ALM counts:** FPGA logic is implemented with lookup tables rather than a separate hardware gate for each Boolean operator. Cyclone V ALMs can implement a single function of up to six inputs in normal mode and can pack certain pairs of functions. Since most CU outputs depend on five opcode bits, a shorter expression may occupy the same LUT resources as a longer one. Quartus also performs its own logic optimization and packing. Consequently, fewer literals do not guarantee fewer ALMs. Equal area does not establish equal timing or identical internal mapping.

V2 remains a reasonable choice when simpler Boolean representation is desirable and the ISA encoding can still be changed. The assembler and any hardcoded opcode comparisons must be updated; the rest of the control matrix is unchanged.

## 5. Further area optimization: eliminate redundant transported signals

Four control outputs can be reconstructed from other controls already present at the consuming stage. Let `S1` and `S0` denote the two `StackOp` bits. The proposed reduced control interface is 21 bits; this preserves the centralized instruction decoder and adds only small local reconstruction expressions, not full opcode decoders in each stage.

| Removed transported signal | Reconstruction equation | Stage | FFs saved |
|---|---|---|---:|
| MemWrite | `(S1 & ~S0) + (MemOp & ~wb_en)` | MEM | 3 |
| MemtoReg | `wb_en & (MemOp + S0)` | MEM | 3 |
| RET | `S0 & ~wb_en` | EX2 | 2 |
| PCStore | `INT + (jmp_call & S1)` | EX2 | 2 |
| **Total** | | | **10** |

| Pipeline register | V1 / V2 control bits | V3 / V4 control bits |
|---|---:|---:|
| ID/EX1 | 25 | 21 |
| EX1/EX2 | 17 | 13 |
| EX2/MEM | 8 | 6 |
| MEM/WB | 2 | 2 |
| **Total** | **52** | **42** |

This approach has already demonstrated a reduction of **10 FFs (19.23%) and 1 ALM (23 → 22, 4.35%)** in the control-pipeline benchmark. It does not imply a saving of 10 ALMs or establish the final full-processor area. Use the decoded, stage-aligned controls for reconstruction, not a temporarily inhibited write enable; preserve stall/flush and interrupt sequencing. Adoption requires checking all actual consumers and instructor approval for the local reconstruction.

Note: V4 uses a separately optimized opcode mapping for the reduced control matrix. Keeping the V2 mapping while reducing the transported controls would be another valid experiment, but its fitted area has not been reported separately.

## 6. Cascading and shared logic inside the centralized CU

A further, independent opportunity is to reuse common intermediate Boolean expressions or previously generated controls within the same combinational CU. No instruction encoding, output interface or pipeline storage changes are required.

For example, V2 independently generates `MemWrite`, `PCStore` and `INT` as three related opcode functions. Instead of repeating their common terms, use the following acyclic dependency chain:

```text
MemWrite = o4 & ~o2 & o1
PCStore  = MemWrite & o0
INT      = PCStore & ~o3
index    = INT & index_in
```

A broader shared implementation is:

```text
T        = ~o2 & o1
B        = T & ~o4
MemWrite = T & o4
PCStore  = MemWrite & o0
INT      = PCStore & ~o3
RET      = B & o0
RTI      = RET & ~o3
MemtoReg = B & ~o0
MemOp    = T & o3 & ~o0
```

For these seven opcode-derived outputs, the independent equations contain 29 literal occurrences. The shared version contains 19 operand occurrences, including the definitions of `T` and `B` and references to intermediate signals. This is an illustrative reduction in repeated logic, not a directly comparable whole-decoder opcode-literal score or a measured ALM saving. The shared equations were checked against all 32 V2 opcodes; `index` additionally uses the external index bit.

Explicit cascading may increase logic depth, while Quartus may already share or flatten the same expressions. Therefore, compare ALMs, combinational ALUTs and timing before adopting a shared implementation. All dependencies must remain combinational and acyclic. No additional pipeline stages are introduced.

## 7. Recommendation and verification status

- Prioritize V2 for the implementation baseline if the team agrees to update the opcode table. It preserves all original controls while simplifying their Boolean representation.
- Retain V4 / reduced-control transport as the next area-saving option, subject to architectural approval and end-to-end verification.
- Treat explicit cascading as an optional CU-only refinement; no additional ALM saving has been demonstrated for it.

The generated V1 and V2 Boolean decoders were rechecked against their instruction control words for all 64 binary opcode/index combinations. The four reconstruction equations also pass the 64-combination truth-table check. Quartus compilation succeeded for all 16 control-path experiments, but HDL functional simulation, full-processor integration and timing comparison remain outstanding. The search does not prove global optimality.

### References

- Team 6 Phase 1 report, instruction encodings and control matrix (pp. 3–6).
- `Team6_CU_Optimizer.zip`: `output/V1_01_boolean/decoder.vhd`, `output/V2_01_boolean/decoder.vhd`, `output/V2_01_case/opcodes.csv`, and `output/V3_01_case/control_bench.vhd`.
- Team 6 Quartus compilation results, including the standalone V1/V2 CU-only tests.
- [Altera Cyclone V Device Handbook — ALM Normal Mode](https://docs.altera.com/r/docs/683375/current/cyclone-v-device-handbook-volume-1-device-interfaces-and-integration/normal-mode?contentId=fuSGiMG_FNdD_XLdMDfjRw).
