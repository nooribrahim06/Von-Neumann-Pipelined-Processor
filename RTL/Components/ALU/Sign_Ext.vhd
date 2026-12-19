LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;
entity sign_ext is
    Port (
        in_data : IN std_logic_vector(15 DOWNTO 0);
        out_data : OUT std_logic_vector(31 DOWNTO 0)
    );
end entity;
architecture sign_ext_arch of sign_ext is
begin
    process (in_data)
    variable temp : std_logic_vector(31 DOWNTO 0);
    begin
        if in_data(15) = '1' then
            temp := (others => '1');
            temp(15 downto 0) := in_data;
        else
            temp := (others => '0');
            temp(15 downto 0) := in_data;
        end if;
        out_data <= temp;
    end process;
end architecture;