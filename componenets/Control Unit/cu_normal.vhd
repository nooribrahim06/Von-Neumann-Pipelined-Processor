library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

-- Control unit ("Arch Design-Control Unit" page).
-- Input : Opcode&index  = IF/ID instruction(31:27) and instruction(16).
-- Output: EX1 / EX2 / MEM / WB control groups + SWP (to the hazard unit).
-- Values follow "Control Signals.xlsx"; opcodes follow "Instruction Bit Details".
entity cu_normal is
    port (
        opcode   : in  opcode_t;
        index_in : in  std_logic;
        ex1_c    : out ex1_ctrl_t;
        ex2_c    : out ex2_ctrl_t;
        mem_c    : out mem_ctrl_t;
        wb_c     : out wb_ctrl_t;
        swp      : out std_logic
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
        swp   <= '0';

        case opcode is
            ------------------------------------------------------------ one operand
            when OP_NOP =>  -- 00000
                null;
<<<<<<< HEAD
            when OP_HLT =>  -- 00001
                mem_c(MEM_HLT) <= '1';
            when OP_SETC => -- 00010
                ex1_c(EX1_SETC) <= '1';
            when OP_NOT =>  -- 00011  (Rsrc1 field = Rdst)
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_NOT;
                wb_c(WB_EN) <= '1';
            when OP_INC =>  -- 00100  (Rsrc1 field = Rdst)
=======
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
>>>>>>> 4501e2b4df095ff647ff138789e3aad811c4ff8f
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                ex1_c(EX1_INC) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_OUT =>  -- 00101
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                mem_c(MEM_OUT) <= '1';
            when OP_IN =>   -- 00110
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_IN;
                wb_c(WB_EN) <= '1';

            ----------------------------------------------------------- two operands
            when OP_ADD =>  -- 01000
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                wb_c(WB_EN) <= '1';
            when OP_SUB =>  -- 01001
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SUB;
                wb_c(WB_EN) <= '1';
            when OP_AND =>  -- 01010
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_AND;
                wb_c(WB_EN) <= '1';
            when OP_IADD => -- 01011
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_ADD;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_CMP =>  -- 01100
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SUB;
            when OP_LDM =>  -- 01101
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_IMM;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_SHR =>  -- 01110  (Rsrc1 field = Rdst)
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SHR;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_SHL =>  -- 01111  (Rsrc1 field = Rdst)
                ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO) <= ALU_SHL;
                ex1_c(EX1_HAS_IMM) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_MOV =>  -- 10000
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                wb_c(WB_EN) <= '1';
            when OP_SWAP => -- 10001  Rdst field = Rd, Rsrc1 field = Rs, Rsrc2 unused.
                            -- Issued as two MOVs by the hazard unit; the ID
                            -- SWAP MUXes (select SWP_HZ) exchange Rdst/Rsrc1:
                            --   SWP_HZ=0 : MOV Rd <- Rs   (read Rsrc1, write Rdst)
                            --   SWP_HZ=1 : MOV Rs <- Rd   (read Rdst,  write Rsrc1)
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                wb_c(WB_EN) <= '1';
                swp <= '1';

            ---------------------------------------------------------------- memory
            when OP_PUSH => -- 10100
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_POP =>  -- 10101
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_TO_REG) <= '1';
                mem_c(MEM_USE) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_LDD =>  -- 10110  (base register in Rsrc2 field)
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                ex1_c(EX1_HAS_IMM) <= '1';
                mem_c(MEM_OP) <= '1';
                mem_c(MEM_TO_REG) <= '1';
                mem_c(MEM_USE) <= '1';
                wb_c(WB_EN) <= '1';
            when OP_STD =>  -- 10111  (data in Rsrc1, base in Rsrc2)
                ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO) <= WB_SEL_REG;
                ex1_c(EX1_HAS_IMM) <= '1';
                mem_c(MEM_OP) <= '1';
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';

            ---------------------------------------------- branch / change of control
            when OP_JZ =>   -- 11000
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_Z;
            when OP_JN =>   -- 11001
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_N;
            when OP_JC =>   -- 11010
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO) <= J_C;
            when OP_JMP =>  -- 11011
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JMP_CALL) <= '1';
            when OP_CALL => -- 11100
                ex1_c(EX1_HAS_IMM) <= '1';
                ex2_c(EX2_JMP_CALL) <= '1';
                mem_c(MEM_PCSTORE) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_RET =>  -- 11101
                mem_c(MEM_RET) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_USE) <= '1';
            when OP_INT =>  -- 11110
                ex2_c(EX2_INDEX) <= index_in;
                mem_c(MEM_INT) <= '1';
                mem_c(MEM_PCSTORE) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_PUSH;
                mem_c(MEM_WRITE) <= '1';
                mem_c(MEM_USE) <= '1';
            when OP_RTI =>  -- 11111
                mem_c(MEM_RET) <= '1';
                mem_c(MEM_RTI) <= '1';
                mem_c(MEM_STACK_HI downto MEM_STACK_LO) <= STACK_POP;
                mem_c(MEM_USE) <= '1';

            when others =>
                null; -- unused opcodes (00111, 10010, 10011): all-zero controls
        end case;
    end process;
end architecture rtl;
