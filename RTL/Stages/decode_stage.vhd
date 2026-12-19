library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- DECODE stage: field extraction, SWAP register MUXes, register file.
-- The control unit is outside; its control groups come in and are packed
-- into ID/EX1 here. The register file write port is driven by WB.
--   SWAP MUXes (select SWP_HZ from the hazard unit):
--     0 : Rdst <- Rdst field, read_reg1 <- Rsrc1 field   (MOV Rd <- Rs)
--     1 : Rdst <- Rsrc1 field, read_reg1 <- Rdst field   (MOV Rs <- Rd)
--   Imm/offset is the NEXT memory word: read_data(15:0) this cycle.
--   ID/EX1.pc = address of the last word of the instruction (IF/ID.pc, or the
--   fetch PC = imm address when has_imm = 1), so PC + 1 in MEM is the return
--   address for both CALL (2 words) and INT (1 word).
entity decode_stage is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        if_id     : in  if_id_reg;
        fetch_pc  : in  std_logic_vector(11 downto 0);
        imm_word  : in  std_logic_vector(15 downto 0);  -- read_data(15:0)
        swp_hz    : in  std_logic;
        bp_pred   : in  std_logic;   -- hazard unit: branch predicted taken
        -- from the control unit
        ex1_c     : in  ex1_ctrl_t;
        ex2_c     : in  ex2_ctrl_t;
        mem_c     : in  mem_ctrl_t;
        wb_c      : in  wb_ctrl_t;
        -- register file write port (from the WB stage)
        wb_we     : in  std_logic;
        wb_waddr  : in  std_logic_vector(2 downto 0);
        wb_wdata  : in  std_logic_vector(31 downto 0);
        -- to the control unit
        opcode    : out opcode_t;
        index     : out std_logic;
        -- to the forwarding unit (load-use check)
        rsrc1     : out std_logic_vector(2 downto 0);
        rsrc2     : out std_logic_vector(2 downto 0);
        -- next ID/EX1 value
        id_ex1_d  : out id_ex1_reg
    );
end entity decode_stage;

architecture rtl of decode_stage is
    signal f_rdst, f_rsrc1, f_rsrc2 : std_logic_vector(2 downto 0);
    signal rdst_m, rsrc1_m          : std_logic_vector(2 downto 0);
    signal rdata1, rdata2           : std_logic_vector(31 downto 0);
begin
    opcode  <= if_id.instr(15 downto 11);   -- instruction(31:27)
    f_rdst  <= if_id.instr(10 downto 8);    -- instruction(26:24)
    f_rsrc1 <= if_id.instr(7 downto 5);     -- instruction(23:21)
    f_rsrc2 <= if_id.instr(4 downto 2);     -- instruction(20:18)
    index   <= if_id.instr(0);              -- instruction(16)

    rdst_m  <= f_rsrc1 when swp_hz = '1' else f_rdst;
    rsrc1_m <= f_rdst  when swp_hz = '1' else f_rsrc1;

    rf : entity work.register_file
        port map (
            clk     => clk,
            rst     => rst,
            we      => wb_we,
            r_addr1 => rsrc1_m,
            r_addr2 => f_rsrc2,
            w_addr  => wb_waddr,
            w_data  => wb_wdata,
            r_data1 => rdata1,
            r_data2 => rdata2
        );

    rsrc1 <= rsrc1_m;
    rsrc2 <= f_rsrc2;

    id_ex1_d.pc         <= fetch_pc when ex1_c(EX1_HAS_IMM) = '1' else if_id.pc;
    id_ex1_d.Rsrc1_data <= rdata1;
    id_ex1_d.Rsrc2_data <= rdata2;
    id_ex1_d.imm        <= imm_word;
    id_ex1_d.Rsrc1      <= rsrc1_m;
    id_ex1_d.Rsrc2      <= f_rsrc2;
    id_ex1_d.Rdst       <= rdst_m;
    id_ex1_d.swp_hz     <= swp_hz;
    id_ex1_d.pred       <= bp_pred;
    -- EX1
    id_ex1_d.setc       <= ex1_c(EX1_SETC);
    id_ex1_d.wb_sel     <= ex1_c(EX1_WB_SEL_HI downto EX1_WB_SEL_LO);
    id_ex1_d.alu_op     <= ex1_c(EX1_ALU_OP_HI downto EX1_ALU_OP_LO);
    id_ex1_d.inc        <= ex1_c(EX1_INC);
    id_ex1_d.has_imm    <= ex1_c(EX1_HAS_IMM);
    -- EX2
    id_ex1_d.jtype      <= ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO);
    id_ex1_d.index      <= ex2_c(EX2_INDEX);
    id_ex1_d.jmp_call   <= ex2_c(EX2_JMP_CALL);
    -- MEM
    id_ex1_d.memtoreg   <= mem_c(MEM_TO_REG);
    id_ex1_d.out_sig    <= mem_c(MEM_OUT);
    id_ex1_d.stackop    <= mem_c(MEM_STACK_HI downto MEM_STACK_LO);
    id_ex1_d.memop      <= mem_c(MEM_OP);
    id_ex1_d.int        <= mem_c(MEM_INT);
    id_ex1_d.mem_write  <= mem_c(MEM_WRITE);
    id_ex1_d.pc_store   <= mem_c(MEM_PCSTORE);
    id_ex1_d.mem_use    <= mem_c(MEM_USE);
    id_ex1_d.ret        <= mem_c(MEM_RET);
    id_ex1_d.rti        <= mem_c(MEM_RTI);
    id_ex1_d.hlt        <= mem_c(MEM_HLT);
    -- WB
    id_ex1_d.wb_en      <= wb_c(WB_EN);
end architecture rtl;
