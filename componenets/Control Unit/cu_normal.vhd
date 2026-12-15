library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

entity cu_normal is
    port (
        opcode   : in  opcode_t;
        index_in : in  std_logic;
        ex1_c    : out ex1_ctrl_t;
        ex2_c    : out ex2_ctrl_t;
        mem_c    : out mem_ctrl_t;
        wb_c     : out wb_ctrl_t
    );
end entity cu_normal;

-- Centralized combinational decoder. No clock, registers or latches.
architecture rtl of cu_normal is
begin
    process(opcode, index_in)
    begin
        ex1_c <= EX1_NOP;
        ex2_c <= EX2_NOP;
        mem_c <= MEM_NOP;
        wb_c  <= WB_NOP;

        case opcode is
            when OP_NOP => -- 00000
                null;
            when OP_HLT => -- 00001
                mem_c(MEM_HLT) <= '1';
            when OP_POP => -- 00010
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_TO_REG) <= '1';
                mem_c(MEM_USE) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_RTI => -- 00011
                mem_c(MEM_RET) <= '1';
                mem_c(MEM_RTI) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_USE) <= '1';
            when OP_ADD => -- 00100
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                wb_c(WB_EN) <= '1';
            when OP_CMP => -- 00101
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SUB;
            when OP_AND => -- 00110
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_AND;
                wb_c(WB_EN) <= '1';
            when OP_SETC => -- 00111
                ex1_c(EX1_SETC) <= '1';
            when OP_JC => -- 01000
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_C;
            when OP_JZ => -- 01001
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_Z;
            when OP_LDD => -- 01010
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                ex1_c(EX1_HAS_IMM) <= '1';
                mem_c(MEM_OP) <= '1';
                mem_c(MEM_TO_REG) <= '1';
                mem_c(MEM_USE) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_RET => -- 01011
                mem_c(MEM_RET) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_USE) <= '1';
            when OP_SHL => -- 01100
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SHL;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_SUB => -- 01101
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SUB;
                wb_c(WB_EN) <= '1';
            when OP_SHR => -- 01110
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SHR;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_NOT => -- 01111
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_NOT;
                wb_c(WB_EN) <= '1';
            when OP_OUT => -- 10000
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                mem_c(MEM_OUT) <= '1';
            when OP_PUSH => -- 10010
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_INT => -- 10011
                mem_c(MEM_INT) <= '1';
                mem_c(MEM_PCSTORE) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
                ex2_c(EX2_INDEX) <= index_in;
            when OP_MOV => -- 10100
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                wb_c(WB_EN) <= '1';
            when OP_SWAP => -- 10110
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                wb_c(WB_SWP) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_JN => -- 11000
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_N;
            when OP_JMP => -- 11001
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JMP_CALL) <= '1';
            when OP_STD => -- 11010
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                ex1_c(EX1_HAS_IMM) <= '1';
                mem_c(MEM_OP) <= '1';
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_CALL => -- 11011
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JMP_CALL) <= '1';
                mem_c(MEM_PCSTORE) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_IADD => -- 11100
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_INC => -- 11101
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                ex1_c(EX1_INC) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_LDM => -- 11110
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_IMM;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_IN => -- 11111
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_IN;
                wb_c(WB_EN) <= '1';
            when others =>
                null; -- reserved opcodes: all-zero controls
        end case;
    end process;
end architecture rtl;
