library ieee;
use ieee.std_logic_1164.all;


-- Compile this package before the control unit and the testbench.
package cpu_pkg is
    constant DATA_WIDTH    : positive := 32;
    constant ADDR_WIDTH    : positive := 12;
    constant OPCODE_WIDTH  : positive := 5;
    constant REG_WIDTH     : positive := 3;
    constant REG_COUNT     : positive := 8;
    -- Every instruction word is 32 bits (see "Instruction Bit Details"):
    --   31:27 opcode | 26:24 Rdst | 23:21 Rsrc1 | 20:18 Rsrc2 | 17 unused
    --   16 index (INT only) | 15:0 unused (Imm/offset lives in the NEXT word)
    -- IF/ID only stores instruction(31:16), which holds every decoded field.
    constant INSTR_WIDTH   : positive := 16;
    constant IMM_WIDTH     : positive := 16;

    subtype word_t    is std_logic_vector(DATA_WIDTH-1 downto 0);
    subtype opcode_t  is std_logic_vector(OPCODE_WIDTH-1 downto 0);
    subtype reg_id_t  is std_logic_vector(REG_WIDTH-1 downto 0);
    subtype addr_t    is std_logic_vector(ADDR_WIDTH-1 downto 0);

    -- Control-word groups, exactly as drawn in "Arch Design-Control Unit":
    --   EX1 : SetC | wb_sel[1:0] | ALUOp[2:0] | INC | has_Imm            (8)
    --   EX2 : JType[1:0] | index | jmp/call                              (4)
    --   MEM : memtoreg | OUT | StackOp[1:0] | MemOp | INT | mem_write |
    --         Pc_Store | mem_use | RET | RTI | HLT                       (12)
    --   WB  : wb_en                                                      (1)
    --   SWP is a separate output that goes only to the hazard unit.
    subtype ex1_ctrl_t is std_logic_vector(7 downto 0);
    subtype ex2_ctrl_t is std_logic_vector(3 downto 0);
    subtype mem_ctrl_t is std_logic_vector(11 downto 0);
    subtype wb_ctrl_t  is std_logic_vector(0 downto 0);

    -- Opcodes from "Instruction Bit Details".
    -- One operand
    constant OP_NOP   : opcode_t := "00000";
    constant OP_HLT   : opcode_t := "00001";
    constant OP_SETC  : opcode_t := "00010";
    constant OP_NOT   : opcode_t := "00011";
    constant OP_INC   : opcode_t := "00100";
    constant OP_OUT   : opcode_t := "00101";
    constant OP_IN    : opcode_t := "00110";
    -- Two operands
    constant OP_ADD   : opcode_t := "01000";
    constant OP_SUB   : opcode_t := "01001";
    constant OP_AND   : opcode_t := "01010";
    constant OP_IADD  : opcode_t := "01011";
    constant OP_CMP   : opcode_t := "01100";
    constant OP_LDM   : opcode_t := "01101";
    constant OP_SHR   : opcode_t := "01110";
    constant OP_SHL   : opcode_t := "01111";
    constant OP_MOV   : opcode_t := "10000";
    constant OP_SWAP  : opcode_t := "10001";  -- Rdst=Rd, Rsrc1=Rs, Rsrc2=0
    -- Memory
    constant OP_PUSH  : opcode_t := "10100";
    constant OP_POP   : opcode_t := "10101";
    constant OP_LDD   : opcode_t := "10110";
    constant OP_STD   : opcode_t := "10111";
    -- Branch and change of control
    constant OP_JZ    : opcode_t := "11000";
    constant OP_JN    : opcode_t := "11001";
    constant OP_JC    : opcode_t := "11010";
    constant OP_JMP   : opcode_t := "11011";
    constant OP_CALL  : opcode_t := "11100";
    constant OP_RET   : opcode_t := "11101";
    constant OP_INT   : opcode_t := "11110";
    constant OP_RTI   : opcode_t := "11111";

    -- Unused: 00111, 10010, 10011; they decode to all-zero controls (NOP).

    -- EX1: SETC | wb_sel | ALUOp | INC | has_imm
    constant EX1_SETC       : natural := 7;
    constant EX1_WB_SEL_HI  : natural := 6;
    constant EX1_WB_SEL_LO  : natural := 5;
    constant EX1_ALU_OP_HI  : natural := 4;
    constant EX1_ALU_OP_LO  : natural := 2;
    constant EX1_INC        : natural := 1;
    constant EX1_HAS_IMM    : natural := 0;
    -- EX2: JType | index | jmp/call
    constant EX2_JTYPE_HI   : natural := 3;
    constant EX2_JTYPE_LO   : natural := 2;
    constant EX2_INDEX      : natural := 1;
    constant EX2_JMP_CALL   : natural := 0;
    -- MEM: memtoreg | OUT | StackOp | MemOp | INT | mem_write | PCStore |
    --      mem_use | RET | RTI | HLT
    constant MEM_TO_REG     : natural := 11;
    constant MEM_OUT        : natural := 10;
    constant MEM_STACK_HI   : natural := 9;
    constant MEM_STACK_LO   : natural := 8;
    constant MEM_OP         : natural := 7;
    constant MEM_INT        : natural := 6;
    constant MEM_WRITE      : natural := 5;
    constant MEM_PCSTORE    : natural := 4;
    constant MEM_USE        : natural := 3;
    constant MEM_RET        : natural := 2;
    constant MEM_RTI        : natural := 1;
    constant MEM_HLT        : natural := 0;
    -- WB: wb_en
    constant WB_EN          : natural := 0;

    subtype alu_op_t   is std_logic_vector(2 downto 0);
    subtype wb_sel_t   is std_logic_vector(1 downto 0);
    subtype jtype_t    is std_logic_vector(1 downto 0);
    subtype stack_op_t is std_logic_vector(1 downto 0);
    constant ALU_NOP : alu_op_t := "000";  -- pass SRC1
    constant ALU_NOT : alu_op_t := "001";
    constant ALU_ADD : alu_op_t := "010";
    constant ALU_SUB : alu_op_t := "011";
    constant ALU_AND : alu_op_t := "100";
    constant ALU_SHR : alu_op_t := "101";
    constant ALU_SHL : alu_op_t := "110";
    constant WB_SEL_ALU  : wb_sel_t := "00";
    constant WB_SEL_REG  : wb_sel_t := "01";  -- forwarded Rsrc1 data
    constant WB_SEL_IN   : wb_sel_t := "10";
    constant WB_SEL_IMM  : wb_sel_t := "11";
    constant J_NONE : jtype_t := "00";
    constant J_Z    : jtype_t := "01";
    constant J_N    : jtype_t := "10";
    constant J_C    : jtype_t := "11";
    constant STACK_NONE : stack_op_t := "00";
    constant STACK_PUSH : stack_op_t := "10";
    constant STACK_POP  : stack_op_t := "11";

    -- Return-address word pushed by CALL / INT / HWINT:
    --   (11:0) return PC, (14:12) CCR = C N Z (INT and HWINT only), rest 0.
    -- RET loads PC from (11:0); RTI also restores CCR from (14:12).
    constant PUSH_FLAGS_HI : natural := 14;
    constant PUSH_FLAGS_LO : natural := 12;

    -- Hazard unit PC_Control encodings (fetch-stage PC MUX select)
    constant PC_SEL_NEXT : std_logic_vector(1 downto 0) := "00"; -- PC + 1
    constant PC_SEL_HOLD : std_logic_vector(1 downto 0) := "01"; -- keep PC
    constant PC_SEL_IMM  : std_logic_vector(1 downto 0) := "10"; -- branch target
    constant PC_SEL_MEM  : std_logic_vector(1 downto 0) := "11"; -- RAM read_data

    -- Hazard unit address_control encodings (memory-unit address MUX select)
    constant ADDR_SEL_DEF   : std_logic_vector(1 downto 0) := "00"; -- PC or MEM stage
    constant ADDR_SEL_RST   : std_logic_vector(1 downto 0) := "01"; -- M[0]
    constant ADDR_SEL_HWINT : std_logic_vector(1 downto 0) := "10"; -- M[1]
    constant ADDR_SEL_INT   : std_logic_vector(1 downto 0) := "11"; -- M[index + 2]

    -- Bubble/NOP values; the hazard controller applies these externally.
    constant EX1_NOP : ex1_ctrl_t := (others => '0');
    constant EX2_NOP : ex2_ctrl_t := (others => '0');
    constant MEM_NOP : mem_ctrl_t := (others => '0');
    constant WB_NOP  : wb_ctrl_t  := (others => '0');
end package cpu_pkg;
