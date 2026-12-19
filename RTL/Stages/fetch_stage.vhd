library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- FETCH stage: PC register + PC MUX + "+1".
-- The RAM is outside (memory_unit); fetch_pc drives its address when the MEM
-- stage is not using it, and read_data comes back one half-cycle later.
--   PC MUX (hazard unit PC_Control):
--     00 PC + 1   01 hold   10 branch target (EX1/EX2.imm)   11 read_data(11:0)
--   IF/ID <= { PC, read_data(31:16) }
entity fetch_stage is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        pc_control    : in  std_logic_vector(1 downto 0);
        branch_target : in  std_logic_vector(11 downto 0);
        read_data     : in  std_logic_vector(31 downto 0);
        pc            : out std_logic_vector(11 downto 0);
        if_id_d       : out if_id_reg
    );
end entity fetch_stage;

architecture rtl of fetch_stage is
    signal pc_q    : std_logic_vector(11 downto 0);
    signal pc_next : std_logic_vector(11 downto 0);
begin
    with pc_control select pc_next <=
        std_logic_vector(unsigned(pc_q) + 1) when PC_SEL_NEXT,
        branch_target                        when PC_SEL_IMM,
        read_data(11 downto 0)               when PC_SEL_MEM,
        pc_q                                 when others;   -- PC_SEL_HOLD

    pc_u : entity work.pc_reg
        port map (clk => clk, rst => rst, pc_next => pc_next, pc => pc_q);

    pc            <= pc_q;
    if_id_d.pc    <= pc_q;
    if_id_d.instr <= read_data(31 downto 16);
end architecture rtl;
