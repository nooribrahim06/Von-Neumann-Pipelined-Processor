library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.pipeline_pkg.all;

-- IF/ID Pipeline Register
entity if_id is
    port (
        clk   : in  std_logic;
        stall : in  std_logic;
        flush : in  std_logic;
        d     : in  if_id_reg;
        q     : out if_id_reg
    );
end entity if_id;

architecture Behavioral of if_id is
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if flush = '1' then
                q <= IF_ID_FLUSH;
            elsif stall = '0' then
                q <= d;
            end if;
        end if;
    end process;
end architecture Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.pipeline_pkg.all;

-- ID/EX1 Pipeline Register
entity id_ex1 is
    port (
        clk   : in  std_logic;
        stall : in  std_logic;
        flush : in  std_logic;
        d     : in  id_ex1_reg;
        q     : out id_ex1_reg
    );
end entity id_ex1;

architecture Behavioral of id_ex1 is
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if flush = '1' then
                q <= ID_EX1_FLUSH;
            elsif stall = '0' then
                q <= d;
            end if;
        end if;
    end process;
end architecture Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.pipeline_pkg.all;

-- EX1/EX2 Pipeline Register
entity ex1_ex2 is
    port (
        clk   : in  std_logic;
        stall : in  std_logic;
        flush : in  std_logic;
        d     : in  ex1_ex2_reg;
        q     : out ex1_ex2_reg
    );
end entity ex1_ex2;

architecture Behavioral of ex1_ex2 is
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if flush = '1' then
                q <= EX1_EX2_FLUSH;
            elsif stall = '0' then
                q <= d;
            end if;
        end if;
    end process;
end architecture Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.pipeline_pkg.all;

-- EX2/MEM Pipeline Register
entity ex2_mem is
    port (
        clk   : in  std_logic;
        stall : in  std_logic;
        flush : in  std_logic;
        d     : in  ex2_mem_reg;
        q     : out ex2_mem_reg
    );
end entity ex2_mem;

architecture Behavioral of ex2_mem is
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if flush = '1' then
                q <= EX2_MEM_FLUSH;
            elsif stall = '0' then
                q <= d;
            end if;
        end if;
    end process;
end architecture Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.pipeline_pkg.all;

-- MEM/WB Pipeline Register
entity mem_wb is
    port (
        clk   : in  std_logic;
        stall : in  std_logic;
        flush : in  std_logic;
        d     : in  mem_wb_reg;
        q     : out mem_wb_reg
    );
end entity mem_wb;

architecture Behavioral of mem_wb is
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if flush = '1' then
                q <= MEM_WB_FLUSH;
            elsif stall = '0' then
                q <= d;
            end if;
        end if;
    end process;
end architecture Behavioral;