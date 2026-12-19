library ieee; use ieee.std_logic_1164.all;
entity tb_fu is end;
architecture t of tb_fu is
  signal fd1,fd2,d1,d2,dd,e12,e2m,mwb : std_logic_vector(2 downto 0) := "000";
  signal swp,we12,we2m,wemwb,ldd,lde12,stall : std_logic := '0';
  signal f1,f2 : std_logic_vector(1 downto 0);
begin
  dut: entity work.FORWARDING_UNIT port map(fd1,fd2,d1,d2,dd,swp,e12,e2m,mwb,we12,we2m,wemwb,ldd,lde12,f1,f2,stall);
  process
    variable errs : natural := 0;
    procedure chk(name: string; e1,e2: std_logic_vector(1 downto 0); es: std_logic) is
    begin
      wait for 1 ns;
      if f1/=e1 or f2/=e2 or stall/=es then errs:=errs+1;
        report "FAIL " & name severity error; end if;
    end procedure;
  begin
    -- 1 normal EX1/EX2 forwarding to Rsrc1
    d1<="001"; d2<="010"; swp<='0'; e12<="001"; we12<='1'; e2m<="001"; we2m<='1'; mwb<="011"; wemwb<='1';
    chk("normal newest wins", "01","00",'0');
    -- 2 R0 is writable -> forwarded
    d1<="000"; d2<="000"; e12<="000"; we12<='1'; we2m<='0'; wemwb<='0';
    chk("R0 forwarded", "01","01",'0');
    -- 3 SWAP R1,R2  MOV2 reads R1; MOV1 (EX1/EX2) wrote R1; older ADD R1 in EX2/MEM
    d1<="001"; d2<="000"; swp<='1'; e12<="001"; we12<='1'; e2m<="001"; we2m<='1'; mwb<="101"; wemwb<='1';
    chk("swap skip MOV1, take EX2/MEM", "10","00",'0');
    -- 4 SWAP, nothing older -> register file
    e2m<="110"; mwb<="101";
    chk("swap skip MOV1, regfile", "00","00",'0');
    -- 5 SWAP after load stall: bubble in EX1/EX2, MOV1 in EX2/MEM, LDD R1 in MEM/WB
    we12<='0'; e2m<="001"; we2m<='1'; mwb<="001"; wemwb<='1';
    chk("swap 1 bubble, take load from MEM/WB", "11","00",'0');
    -- 6 SWAP 1 bubble, nothing older -> regfile
    mwb<="111";
    chk("swap 1 bubble, regfile", "00","00",'0');
    -- 7 SWAP R1,R2 ; SWAP R1,R3 : MOV2b in EX1 reads R1
    --   EX1/EX2 = MOV1b (R1), EX2/MEM = MOV2a (R2), MEM/WB = MOV1a (R1) -> take MOV1a
    e12<="001"; we12<='1'; e2m<="010"; we2m<='1'; mwb<="001"; wemwb<='1';
    chk("back-to-back swaps", "11","00",'0');
    -- 8 Rsrc2 path unaffected by swp
    d2<="010"; 
    chk("swp leaves Rsrc2 alone", "11","10",'0');
    -- 9 same values, swp=0 -> normal (MOV1 forwarded)
    swp<='0';
    chk("not swap: newest", "01","10",'0');
    -- 10 load-use stall on R0 (ID/EX1 is LDD R0, ID reads R0)
    we12<='0'; we2m<='0'; wemwb<='0'; fd1<="000"; fd2<="011"; dd<="000"; ldd<='1';
    chk("load-use stall R0", "00","00",'1');
    -- 11 load 2 ahead (EX1/EX2) stalls too
    ldd<='0'; dd<="111"; lde12<='1'; e12<="011";
    chk("load-use stall EX1/EX2", "00","00",'1');
    report "FU TB done, errors=" & integer'image(errs); wait;
  end process;
end;
