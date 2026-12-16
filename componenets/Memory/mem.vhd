library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity memory is
    port (
        clk, wr       : in std_logic;
        address       : in std_logic_vector(11 downto 0);
        in_writeData  : in std_logic_vector(31 downto 0);
        out_readData  : out std_logic_vector(31 downto 0)
    );
end memory;

architecture ram of memory is

    -- Memory organization
    type ram_type is array (0 to 4095)
        of std_logic_vector(31 downto 0);

    signal mem : ram_type;

    -- Request dedicated M10K blocks
    attribute ramstyle : string;
    attribute ramstyle of mem : signal is "M10K, no_rw_check";

    -- Memory initialization
    attribute ram_init_file : string;
    attribute ram_init_file of mem : signal is "program.mif";

begin

    process(clk)
    begin
        if rising_edge(clk) then
            -- Write operation
            if wr = '1' then
                mem(to_integer(unsigned(address))) <= in_writeData;
            end if;
        end if;
    end process;

    process(clk)
    begin
        if falling_edge(clk) then
            -- Synchronous read operation
            out_readData <= mem(to_integer(unsigned(address)));
        end if;
    end process;

end ram;