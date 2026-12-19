library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Stack pointer (inside the memory stage). Reset value 2^12 - 1 = 4095.
--   dec : PUSH / CALL / INT / HWINT  ->  X[SP] <- data ; SP -= 1
--   inc : POP / RET / RTI            ->  SP += 1 ; data <- X[SP]
-- sp_plus1 is the pop address (and the incremented value).
entity sp_reg is
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        inc      : in  std_logic;
        dec      : in  std_logic;
        sp       : out std_logic_vector(11 downto 0);
        sp_plus1 : out std_logic_vector(11 downto 0)
    );
end entity sp_reg;

architecture rtl of sp_reg is
    signal sp_q   : unsigned(11 downto 0);
    signal sp_inc : unsigned(11 downto 0);
begin
    sp_inc <= sp_q + 1;

    process(clk, rst)
    begin
        if rst = '1' then
            sp_q <= (others => '1');           -- 4095
        elsif rising_edge(clk) then
            if inc = '1' then
                sp_q <= sp_inc;
            elsif dec = '1' then
                sp_q <= sp_q - 1;
            end if;
        end if;
    end process;

    sp       <= std_logic_vector(sp_q);
    sp_plus1 <= std_logic_vector(sp_inc);
end architecture rtl;
