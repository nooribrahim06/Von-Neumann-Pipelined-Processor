library ieee;
use ieee.std_logic_1164.all;
use work.pipeline_pkg.all;

-- WRITE-BACK stage: drives the register-file write port (the register file
-- lives in the decode stage and writes on the falling edge).
entity wb_stage is
    port (
        mem_wb : in  mem_wb_reg;
        we     : out std_logic;
        waddr  : out std_logic_vector(2 downto 0);
        wdata  : out std_logic_vector(31 downto 0)
    );
end entity wb_stage;

architecture rtl of wb_stage is
begin
    we    <= mem_wb.wb_en;
    waddr <= mem_wb.Rdst;
    wdata <= mem_wb.wb_data;
end architecture rtl;
