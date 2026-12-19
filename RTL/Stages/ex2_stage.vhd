library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.pipeline_pkg.all;

-- EXECUTE-2 stage: branch resolution (static not-taken prediction) and the
-- LDD/STD address adder (Rsrc2_data + offset).
--   jmp_result = jmp/call  OR  (JType selects C/N/Z from EX1/EX2 and it is 1)
entity ex2_stage is
    port (
        ex1_ex2       : in  ex1_ex2_reg;
        jmp_result    : out std_logic;
        branch_target : out std_logic_vector(11 downto 0);
        ex2_mem_d     : out ex2_mem_reg
    );
end entity ex2_stage;

architecture rtl of ex2_stage is
    signal flag    : std_logic;
    signal address : std_logic_vector(31 downto 0);
begin
    with ex1_ex2.jtype select flag <=
        ex1_ex2.CCR(0) when J_Z,
        ex1_ex2.CCR(1) when J_N,
        ex1_ex2.CCR(2) when J_C,
        '0'            when others;

    jmp_result    <= ex1_ex2.jmp_call or flag;
    branch_target <= ex1_ex2.imm(11 downto 0);

    adder : entity work.EX2_ALU
        port map (Rsrc2 => ex1_ex2.Rsrc2_data, imm_off => ex1_ex2.imm, address => address);

    ex2_mem_d.pc        <= ex1_ex2.pc;
    ex2_mem_d.wb_data   <= ex1_ex2.wb_data;
    ex2_mem_d.mem_addr  <= address(11 downto 0);
    ex2_mem_d.Rdst      <= ex1_ex2.Rdst;
    ex2_mem_d.memtoreg  <= ex1_ex2.memtoreg;
    ex2_mem_d.out_sig   <= ex1_ex2.out_sig;
    ex2_mem_d.stackop   <= ex1_ex2.stackop;
    ex2_mem_d.memop     <= ex1_ex2.memop;
    ex2_mem_d.int       <= ex1_ex2.int;
    ex2_mem_d.mem_write <= ex1_ex2.mem_write;
    ex2_mem_d.pc_store  <= ex1_ex2.pc_store;
    ex2_mem_d.mem_use   <= ex1_ex2.mem_use;
    ex2_mem_d.ret       <= ex1_ex2.ret;
    ex2_mem_d.rti       <= ex1_ex2.rti;
    ex2_mem_d.hlt       <= ex1_ex2.hlt;
    ex2_mem_d.wb_en     <= ex1_ex2.wb_en;
end architecture rtl;
