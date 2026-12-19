library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- Top level: 6-stage pipelined Von Neumann processor.
--   Stages      : fetch_stage, decode_stage, ex1_stage, ex2_stage, mem_stage, wb_stage
--   Pipeline    : IF/ID, ID/EX1, EX1/EX2, EX2/MEM, MEM/WB   (registers.vhd)
--   Outside     : memory_unit (RAM shared by fetch and MEM), cu_normal,
--                 FORWARDING_UNIT, Hazard_Unit, branch_predictor
--   DYNAMIC_BP  : false = static not-taken prediction (the ranked version)
--                 true  = 2-bit dynamic branch prediction (bonus version)
entity processor is
    generic (
        DYNAMIC_BP : boolean := false
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;                      -- RESET.IN
        intr_in  : in  std_logic;                      -- INTR.IN
        in_port  : in  std_logic_vector(31 downto 0);  -- IN.PORT
        out_port : out std_logic_vector(31 downto 0)   -- OUT.PORT
    );
end entity processor;

architecture structural of processor is
    -- pipeline registers (d = input, q = output)
    signal if_id_d,   if_id_q   : if_id_reg;
    signal id_ex1_d,  id_ex1_q  : id_ex1_reg;
    signal ex1_ex2_d, ex1_ex2_q : ex1_ex2_reg;
    signal ex2_mem_d, ex2_mem_q : ex2_mem_reg;
    signal mem_wb_d,  mem_wb_q  : mem_wb_reg;

    -- hazard unit
    signal pc_control, address_control : std_logic_vector(1 downto 0);
    signal flush, stall                : std_logic_vector(0 to 4);
    signal hwint_hz, swp_hz, mem_write_control : std_logic;

    -- branch predictor
    signal predict_taken, predict_used : std_logic;
    signal bp_redirect                 : std_logic;
    signal bp_target                   : std_logic_vector(11 downto 0);

    -- control unit
    signal opcode    : opcode_t;
    signal index     : std_logic;
    signal ex1_c     : ex1_ctrl_t;
    signal ex2_c     : ex2_ctrl_t;
    signal mem_c     : mem_ctrl_t;
    signal wb_c      : wb_ctrl_t;
    signal swp       : std_logic;

    -- forwarding unit
    signal fd_rsrc1, fd_rsrc2   : std_logic_vector(2 downto 0);
    signal fwd1_sel, fwd2_sel   : std_logic_vector(1 downto 0);
    signal forward_stall        : std_logic;

    -- datapath
    signal fetch_pc      : std_logic_vector(11 downto 0);
    signal read_data     : std_logic_vector(31 downto 0);
    signal jmp_result    : std_logic;
    signal branch_target : std_logic_vector(11 downto 0);
    signal ccr           : std_logic_vector(2 downto 0);
    signal mem_ccr       : std_logic_vector(2 downto 0);
    signal ccr_restore   : std_logic;
    signal ex1_squash    : std_logic;
    signal stack_addr    : std_logic_vector(11 downto 0);
    signal sp            : std_logic_vector(11 downto 0);
    signal wb_we         : std_logic;
    signal wb_waddr      : std_logic_vector(2 downto 0);
    signal wb_wdata      : std_logic_vector(31 downto 0);
begin

    ---------------------------------------------------------------- memory
    mem_u : entity work.memory_unit
        port map (
            clk               => clk,
            fetch_pc          => fetch_pc,
            mem_addr          => ex2_mem_q.mem_addr,
            stack_addr        => stack_addr,
            memop             => ex2_mem_q.memop,
            mem_use           => ex2_mem_q.mem_use,
            mem_write         => ex2_mem_q.mem_write,
            pc_store          => ex2_mem_q.pc_store,
            int_push          => ex2_mem_q.int,
            ret_pc            => ex2_mem_q.pc,
            wb_data           => ex2_mem_q.wb_data,
            ccr               => ccr,
            int_index         => ex1_ex2_q.index,
            address_control   => address_control,
            hwint_hz          => hwint_hz,
            mem_write_control => mem_write_control,
            read_data         => read_data
        );

    ---------------------------------------------------------------- IF
    if_u : entity work.fetch_stage
        port map (
            clk           => clk,
            rst           => rst,
            pc_control    => pc_control,
            branch_target => bp_target,
            read_data     => read_data,
            pc            => fetch_pc,
            if_id_d       => if_id_d
        );

    if_id_r : entity work.if_id
        port map (clk => clk, stall => stall(0), flush => flush(0), d => if_id_d, q => if_id_q);

    ---------------------------------------------------------------- ID
    cu_u : entity work.cu_normal
        port map (opcode => opcode, index_in => index,
                  ex1_c => ex1_c, ex2_c => ex2_c, mem_c => mem_c, wb_c => wb_c, swp => swp);

    id_u : entity work.decode_stage
        port map (
            clk      => clk,
            rst      => rst,
            if_id    => if_id_q,
            fetch_pc => fetch_pc,
            imm_word => read_data(15 downto 0),
            swp_hz   => swp_hz,
            bp_pred  => predict_used,
            ex1_c    => ex1_c,
            ex2_c    => ex2_c,
            mem_c    => mem_c,
            wb_c     => wb_c,
            wb_we    => wb_we,
            wb_waddr => wb_waddr,
            wb_wdata => wb_wdata,
            opcode   => opcode,
            index    => index,
            rsrc1    => fd_rsrc1,
            rsrc2    => fd_rsrc2,
            id_ex1_d => id_ex1_d
        );

    id_ex1_r : entity work.id_ex1
        port map (clk => clk, stall => stall(1), flush => flush(1), d => id_ex1_d, q => id_ex1_q);

    ---------------------------------------------------------------- EX1
    ex1_squash <= flush(2) or stall(2);

    ex1_u : entity work.ex1_stage
        port map (
            clk          => clk,
            rst          => rst,
            id_ex1       => id_ex1_q,
            fwd1_sel     => fwd1_sel,
            fwd2_sel     => fwd2_sel,
            ex1_ex2_data => ex1_ex2_q.wb_data,
            ex2_mem_data => ex2_mem_q.wb_data,
            mem_wb_data  => mem_wb_q.wb_data,
            in_port      => in_port,
            mem_ccr      => mem_ccr,
            ccr_restore  => ccr_restore,
            jmp_res      => jmp_result,
            jmp_type     => ex1_ex2_q.jtype,
            ex1_squash   => ex1_squash,
            ccr          => ccr,
            ex1_ex2_d    => ex1_ex2_d
        );

    ex1_ex2_r : entity work.ex1_ex2
        port map (clk => clk, stall => stall(2), flush => flush(2), d => ex1_ex2_d, q => ex1_ex2_q);

    ---------------------------------------------------------------- EX2
    ex2_u : entity work.ex2_stage
        port map (
            ex1_ex2       => ex1_ex2_q,
            jmp_result    => jmp_result,
            branch_target => branch_target,
            ex2_mem_d     => ex2_mem_d
        );

    ex2_mem_r : entity work.ex2_mem
        port map (clk => clk, stall => stall(3), flush => flush(3), d => ex2_mem_d, q => ex2_mem_q);

    ---------------------------------------------------------------- MEM
    mem_s : entity work.mem_stage
        port map (
            clk         => clk,
            rst         => rst,
            ex2_mem     => ex2_mem_q,
            read_data   => read_data,
            hwint_hz    => hwint_hz,
            stack_addr  => stack_addr,
            sp          => sp,
            mem_ccr     => mem_ccr,
            ccr_restore => ccr_restore,
            out_port    => out_port,
            mem_wb_d    => mem_wb_d
        );

    mem_wb_r : entity work.mem_wb
        port map (clk => clk, stall => stall(4), flush => flush(4), d => mem_wb_d, q => mem_wb_q);

    ---------------------------------------------------------------- WB
    wb_u : entity work.wb_stage
        port map (mem_wb => mem_wb_q, we => wb_we, waddr => wb_waddr, wdata => wb_wdata);

    ---------------------------------------------------------------- branch prediction
    bp_u : entity work.branch_predictor
        generic map (ENABLE => DYNAMIC_BP)
        port map (
            clk             => clk,
            rst             => rst,
            id_jtype        => ex2_c(EX2_JTYPE_HI downto EX2_JTYPE_LO),
            id_jmp_call     => ex2_c(EX2_JMP_CALL),
            predict_taken   => predict_taken,
            ex2_jtype       => ex1_ex2_q.jtype,
            ex2_pc          => ex1_ex2_q.pc,
            ex2_imm         => branch_target,
            ex2_pred        => ex1_ex2_q.pred,
            ex2_taken       => jmp_result,
            redirect        => bp_redirect,
            redirect_target => bp_target
        );

    ---------------------------------------------------------------- forwarding
    fu_u : entity work.FORWARDING_UNIT
        port map (
            F_D_Rsrc1           => fd_rsrc1,
            F_D_Rsrc2           => fd_rsrc2,
            D_EX1_Rsrc1         => id_ex1_q.Rsrc1,
            D_EX1_Rsrc2         => id_ex1_q.Rsrc2,
            D_EX1_Rdst          => id_ex1_q.Rdst,
            D_EX1_swp_hz        => id_ex1_q.swp_hz,
            EX1_EX2_Rdst        => ex1_ex2_q.Rdst,
            EX2_Mem_Rdst        => ex2_mem_q.Rdst,
            Mem_Wb_Rdst         => mem_wb_q.Rdst,
            Ex1_Ex2_wb_en       => ex1_ex2_q.wb_en,
            Ex2_Mem_wb_en       => ex2_mem_q.wb_en,
            Mem_WB_wb_en        => mem_wb_q.wb_en,
            D_Ex1_wb_memtoreg   => id_ex1_q.memtoreg,
            Ex1_Ex2_wb_memtoreg => ex1_ex2_q.memtoreg,
            EX1_Rsrc1_Frwrd     => fwd1_sel,
            EX1_Rsrc2_Frwrd     => fwd2_sel,
            Hazard_Frwrd        => forward_stall
        );

    ---------------------------------------------------------------- hazards
    hz_u : entity work.Hazard_Unit
        port map (
            clk               => clk,
            rst               => rst,
            SWP               => swp,
            has_imm           => ex1_c(EX1_HAS_IMM),
            INT               => ex1_ex2_q.int,
            RET               => ex1_ex2_q.ret,
            RTI               => ex1_ex2_q.rti,
            HLT               => ex1_ex2_q.hlt,
            jmp_result        => bp_redirect,
            forward_stall     => forward_stall,
            mem_use           => ex2_mem_q.mem_use,
            HWINT             => intr_in,
            predict_taken     => predict_taken,
            HWINT_HZ          => hwint_hz,
            predict_used      => predict_used,
            PC_Control        => pc_control,
            address_control   => address_control,
            mem_write_control => mem_write_control,
            SWP_HZ            => swp_hz,
            flush             => flush,
            stall             => stall
        );

end architecture structural;
