library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- MEMORY stage: SP register, stack address MUX, memtoreg MUX, OUT.PORT.
-- The RAM itself is in memory_unit (shared with fetch).
--   stack address: PUSH-type (StackOp = 10) -> SP,  POP-type (11) -> SP + 1
--   SP: StackOp = 11 -> SP + 1,  StackOp = 10 or HWINT push -> SP - 1
--   memtoreg MUX: 1 -> read_data (POP/LDD), 0 -> EX2/MEM.wb_data
--   RTI: CCR restore from read_data(14:12) in the same cycle.
entity mem_stage is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        ex2_mem     : in  ex2_mem_reg;
        read_data   : in  std_logic_vector(31 downto 0);
        hwint_hz    : in  std_logic;
        stack_addr  : out std_logic_vector(11 downto 0);
        sp          : out std_logic_vector(11 downto 0);
        mem_ccr     : out std_logic_vector(2 downto 0);
        ccr_restore : out std_logic;
        out_port    : out std_logic_vector(31 downto 0);
        mem_wb_d    : out mem_wb_reg
    );
end entity mem_stage;

architecture rtl of mem_stage is
    signal sp_q, sp_p1 : std_logic_vector(11 downto 0);
    signal sp_inc, sp_dec : std_logic;
begin
    sp_inc <= '1' when ex2_mem.stackop = STACK_POP else '0';
    sp_dec <= '1' when ex2_mem.stackop = STACK_PUSH or hwint_hz = '1' else '0';

    sp_u : entity work.sp_reg
        port map (clk => clk, rst => rst, inc => sp_inc, dec => sp_dec,
                  sp => sp_q, sp_plus1 => sp_p1);

    stack_addr <= sp_p1 when ex2_mem.stackop = STACK_POP else sp_q;
    sp         <= sp_q;

    mem_ccr     <= read_data(PUSH_FLAGS_HI downto PUSH_FLAGS_LO);
    ccr_restore <= ex2_mem.rti;

    process(clk, rst)
    begin
        if rst = '1' then
            out_port <= (others => '0');
        elsif rising_edge(clk) then
            if ex2_mem.out_sig = '1' then
                out_port <= ex2_mem.wb_data;
            end if;
        end if;
    end process;

    mem_wb_d.wb_data <= read_data when ex2_mem.memtoreg = '1' else ex2_mem.wb_data;
    mem_wb_d.Rdst    <= ex2_mem.Rdst;
    mem_wb_d.wb_en   <= ex2_mem.wb_en;
end architecture rtl;
