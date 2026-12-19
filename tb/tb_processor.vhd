library ieee; use ieee.std_logic_1164.all;
entity tb_processor is
  generic (INTR_AT    : integer := -1;      -- cycle at which INTR.IN pulses (-1 = never)
           DYNAMIC_BP : boolean := false);  -- true = 2-bit dynamic branch prediction
end;
architecture t of tb_processor is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal intr : std_logic := '0';
  signal inp : std_logic_vector(31 downto 0) := x"12345678";
  signal outp : std_logic_vector(31 downto 0);
begin
  clk <= not clk after 5 ns;
  dut : entity work.processor generic map (DYNAMIC_BP => DYNAMIC_BP) port map (clk, rst, intr, inp, outp);
  process begin
    rst <= '1'; wait for 20 ns; wait until falling_edge(clk); rst <= '0';
    if INTR_AT >= 0 then
      for i in 1 to INTR_AT loop wait until rising_edge(clk); end loop;
      wait until falling_edge(clk); intr <= '1';
      wait until falling_edge(clk); intr <= '0';
    end if;
    wait;
  end process;
end;
