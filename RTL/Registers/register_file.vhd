library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity register_file is
port(

    clk,rst,we: in std_logic;
    r_addr1,r_addr2,w_addr:in std_logic_vector(2 downto 0); -- 3bits
    w_data: in std_logic_vector(31 downto 0);
    r_data1,r_data2:out std_logic_vector(31 downto 0)

);
end entity;

architecture behavioral of register_file is
  type reg_array_t is array(0 to 7) of std_logic_vector(31 downto 0);
  signal regs: reg_array_t := (others => (others=> '0'));

begin
  
  -- Write on the FALLING edge (first half of the cycle), read asynchronously,
  -- so an instruction in ID sees a value written by WB in the same cycle.
  process(clk,rst)
  begin
    if rst ='1' then 
      regs<= (others => (others=>'0'));
    elsif falling_edge(clk) then 
      -- R0..R7 are all general-purpose (R0 is writable).
      if we = '1' then
        regs(to_integer(unsigned(w_addr))) <= w_data;
      end if;
    end if;
  end process;

  r_data1 <= regs(to_integer(unsigned(r_addr1)));
  r_data2 <= regs(to_integer(unsigned(r_addr2)));

end architecture;