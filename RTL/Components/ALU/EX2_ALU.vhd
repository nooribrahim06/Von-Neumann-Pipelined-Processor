LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;
entity EX2_ALU is port 
    (
        Rsrc2 : in STD_LOGIC_VECTOR (31 downto 0) ; -- EX1/EX2.Rsrc2_data (LDD/STD base)
        imm_off : in STD_LOGIC_VECTOR (31 downto 0) ;
        address : out STD_LOGIC_VECTOR (31 downto 0) 

    );
end entity;
architecture rtl of EX2_ALU is
begin

    address <= STD_LOGIC_VECTOR( SIGNED( (UNSIGNED(Rsrc2)) + ( UNSIGNED(imm_off))));
end architecture;