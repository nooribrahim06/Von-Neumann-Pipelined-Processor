library ieee;
use ieee.std_logic_1164.all;

-- Program counter register (inside the fetch stage).
-- The fetch stage chooses pc_next; on reset the PC is cleared and the hazard
-- unit (S_RST_LOAD) then loads PC <= M[0] through the PC MUX.
entity pc_reg is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        pc_next : in  std_logic_vector(11 downto 0);
        pc      : out std_logic_vector(11 downto 0)
    );
end entity pc_reg;

architecture rtl of pc_reg is
begin
    process(clk, rst)
    begin
        if rst = '1' then
            pc <= (others => '0');
        elsif rising_edge(clk) then
            pc <= pc_next;
        end if;
    end process;
end architecture rtl;
