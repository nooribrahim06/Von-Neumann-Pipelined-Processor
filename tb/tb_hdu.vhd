library ieee; use ieee.std_logic_1164.all;
entity tb_hdu is end;
architecture t of tb_hdu is
  signal clk,rst,swp,himm,int,ret,rti,hlt,jr,fs,mu,hw : std_logic := '0';
  signal hwhz,mwc,swphz : std_logic; signal pcc,ac : std_logic_vector(1 downto 0);
  signal fl,st : std_logic_vector(0 to 4);
begin
  clk <= not clk after 5 ns;
  dut: entity work.Hazard_Unit port map(clk,rst,swp,himm,int,ret,rti,hlt,jr,fs,mu,hw,hwhz,pcc,ac,mwc,swphz,fl,st);
  process
    variable errs: natural := 0;
    procedure chk(n: string; e_swphz, e_st0, e_fl1: std_logic; e_pc: std_logic_vector(1 downto 0)) is begin
      wait for 1 ns;
      if swphz/=e_swphz or st(0)/=e_st0 or fl(1)/=e_fl1 or pcc/=e_pc then errs:=errs+1;
        report "FAIL " & n & " swphz=" & std_logic'image(swphz) & " st0=" & std_logic'image(st(0)) & " fl1=" & std_logic'image(fl(1)) severity error; end if;
    end procedure;
  begin
    rst<='1'; wait until rising_edge(clk); wait until rising_edge(clk); rst<='0';
    wait until rising_edge(clk);            -- S_RST_LOAD -> S_NORMAL
    -- plain SWAP: cycle1 hold (MOV1), cycle2 release (MOV2)
    swp<='1'; chk("swap c1", '0','1','0',"01");
    wait until rising_edge(clk); chk("swap c2", '1','0','0',"00");
    wait until rising_edge(clk); swp<='0'; chk("after swap", '0','0','0',"00");
    -- SWAP where MOV2 hits a load-use stall in cycle 2
    wait until rising_edge(clk); swp<='1'; chk("swap2 c1", '0','1','0',"01");
    wait until rising_edge(clk); fs<='1'; chk("swap2 c2 stalled", '1','1','1',"01");
    wait until rising_edge(clk); fs<='0'; chk("swap2 c2 retry", '1','0','0',"00");
    wait until rising_edge(clk); swp<='0'; chk("after swap2", '0','0','0',"00");
    report "HDU TB done, errors=" & integer'image(errs); wait;
  end process;
end;
