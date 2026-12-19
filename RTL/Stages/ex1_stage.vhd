library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- EXECUTE-1 stage: forwarding MUXes, sign extend, ALU, wb_sel MUX, CCR.
--   Forwarding select (from the forwarding unit):
--     00 ID/EX1 data   01 EX1/EX2.wb_data   10 EX2/MEM.wb_data   11 MEM/WB.wb_data
--   ALU B MUX (INC & has_imm): INC -> 1, has_imm -> sign-extended imm, else Rsrc2
--   wb_sel MUX: 00 ALU   01 Rsrc1 (MOV/OUT/PUSH/STD data)   10 IN.PORT   11 imm
entity ex1_stage is
    port (
        clk            : in  std_logic;
        rst            : in  std_logic;
        id_ex1         : in  id_ex1_reg;
        -- forwarding
        fwd1_sel       : in  std_logic_vector(1 downto 0);
        fwd2_sel       : in  std_logic_vector(1 downto 0);
        ex1_ex2_data   : in  std_logic_vector(31 downto 0);
        ex2_mem_data   : in  std_logic_vector(31 downto 0);
        mem_wb_data    : in  std_logic_vector(31 downto 0);
        -- input port
        in_port        : in  std_logic_vector(31 downto 0);
        -- CCR control
        mem_ccr        : in  std_logic_vector(2 downto 0);  -- flags popped by RTI
        ccr_restore    : in  std_logic;                     -- RTI in MEM
        jmp_res        : in  std_logic;                     -- taken branch in EX2
        jmp_type       : in  std_logic_vector(1 downto 0);  -- EX1/EX2.jtype
        ex1_squash     : in  std_logic;                     -- flush(2) or stall(2)
        -- outputs
        ccr            : out std_logic_vector(2 downto 0);  -- C N Z (next value)
        ex1_ex2_d      : out ex1_ex2_reg
    );
end entity ex1_stage;

architecture rtl of ex1_stage is
    signal src1, src2, alu_b, alu_out, imm32, wb_val : std_logic_vector(31 downto 0);
    signal alu_flags, alu_flags_en, ccr_s            : std_logic_vector(2 downto 0);
begin
    with fwd1_sel select src1 <=
        ex1_ex2_data      when "01",
        ex2_mem_data      when "10",
        mem_wb_data       when "11",
        id_ex1.Rsrc1_data when others;

    with fwd2_sel select src2 <=
        ex1_ex2_data      when "01",
        ex2_mem_data      when "10",
        mem_wb_data       when "11",
        id_ex1.Rsrc2_data when others;

    se : entity work.sign_ext
        port map (in_data => id_ex1.imm, out_data => imm32);

    alu_b <= x"00000001" when id_ex1.inc = '1' else
             imm32       when id_ex1.has_imm = '1' else
             src2;

    alu : entity work.EX1_ALU
        port map (
            ALU_Op      => id_ex1.alu_op,
            SRC1        => src1,
            SRC2        => alu_b,
            Ex1_Alu_out => alu_out,
            crr_en      => alu_flags_en,
            EX1_CRR     => alu_flags
        );

    with id_ex1.wb_sel select wb_val <=
        src1    when WB_SEL_REG,
        in_port when WB_SEL_IN,
        imm32   when WB_SEL_IMM,
        alu_out when others;

    ccr_u : entity work.CCr_reg
        port map (
            Mem_CCr     => mem_ccr,
            Alu1_CCr    => alu_flags,
            Alu1_CCr_en => alu_flags_en,
            setc        => id_ex1.setc,
            jmp_type    => jmp_type,
            jmp_res     => jmp_res,
            ex1_squash  => ex1_squash,
            alu_mem_sel => ccr_restore,
            clk         => clk,
            rst         => rst,
            CCR_Out     => ccr_s
        );
    ccr <= ccr_s;

    ex1_ex2_d.pc         <= id_ex1.pc;
    ex1_ex2_d.wb_data    <= wb_val;
    ex1_ex2_d.imm        <= imm32;
    ex1_ex2_d.Rdst       <= id_ex1.Rdst;
    ex1_ex2_d.Rsrc2_data <= src2;
    ex1_ex2_d.CCR        <= ccr_s;
    ex1_ex2_d.pred       <= id_ex1.pred;
    ex1_ex2_d.jtype      <= id_ex1.jtype;
    ex1_ex2_d.index      <= id_ex1.index;
    ex1_ex2_d.jmp_call   <= id_ex1.jmp_call;
    ex1_ex2_d.memtoreg   <= id_ex1.memtoreg;
    ex1_ex2_d.out_sig    <= id_ex1.out_sig;
    ex1_ex2_d.stackop    <= id_ex1.stackop;
    ex1_ex2_d.memop      <= id_ex1.memop;
    ex1_ex2_d.int        <= id_ex1.int;
    ex1_ex2_d.mem_write  <= id_ex1.mem_write;
    ex1_ex2_d.pc_store   <= id_ex1.pc_store;
    ex1_ex2_d.mem_use    <= id_ex1.mem_use;
    ex1_ex2_d.ret        <= id_ex1.ret;
    ex1_ex2_d.rti        <= id_ex1.rti;
    ex1_ex2_d.hlt        <= id_ex1.hlt;
    ex1_ex2_d.wb_en      <= id_ex1.wb_en;
end architecture rtl;
