LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;
Entity EX1_ALU is
    Port (
        ALU_Op : IN std_logic_vector(2 DOWNTo 0);
        SRC1 : In std_logic_vector (31 DOWNTO 0);
        SRC2 : In std_logic_vector (31 DOWNTO 0);
        Ex1_Alu_out : OUt std_logic_vector (31 DOWNTO 0);
        crr_en : out std_logic_vector (2 downto 0);
        EX1_CRR : out std_logic_vector (2 downto 0)
    );
end entity;
architecture Alu of EX1_ALU is
begin
    process (ALU_Op, SRC1, SRC2)
    variable sum : UNSIGNED (32 downto 0);
    variable logical32 : STD_LOGIC_VECTOR(31 DOWNTO 0);
    variable logical33 : STD_LOGIC_VECTOR(32 DOWNTO 0);
    variable n : NATURAL range 0 to 31;
    variable final_res : STD_LOGIC_VECTOR(31 DOWNTO 0);
    variable carry_flag : STD_LOGIC ;
    begin
        carry_flag := '0';
        case ALU_Op is

            when "000" =>
            final_res := SRC1;
            Crr_en <= "000";


            when "001" => 
                final_res := not SRC1;
                Crr_en <= "011";

                when "010" => 
                sum := ('0' & UNSIGNED(SRC1)) + ( '0' &  UNSIGNED(SRC2));
                final_res := STD_LOGIC_VECTOR( SIGNED(sum(31 downto 0)) );
                carry_flag := sum(32);
                Crr_en <= "111";

                when "011" => 
                sum := ('0' &  UNSIGNED(SRC1)) - ( '0' &  UNSIGNED(SRC2));
                final_res := STD_LOGIC_VECTOR( SIGNED(sum(31 downto 0)) );
                carry_flag := sum(32);
                Crr_en <= "111";

                when "100" => 
                logical32 := SRC1 and src2;
                final_res := logical32;
                Crr_en <= "011";

                when "101" => 
                n:= to_integer(UNSIGNED(src2(4 downto 0)));  -- 5-bit shift amount
                logical32 := std_logic_vector(shift_right(unsigned(SRC1), n));
                final_res := logical32;
                Crr_en <= "011";

                when "110" => 
                n:= to_integer(UNSIGNED(src2(4 downto 0)));  -- 5-bit shift amount
                logical33 := std_logic_vector(shift_left('0' & (UNSIGNED(SRC1)), n));
                final_res := logical33(31 downto 0);
                carry_flag := logical33(32);
                Crr_en <= "111";

                when others =>
                final_res := (others => '0');
                Crr_en <= "000";
        end case;

        Ex1_Alu_out <= final_res;
        if (final_res = x"00000000") then
            EX1_CRR(0) <= '1';
        else
            EX1_CRR(0) <= '0';
        end if;
        EX1_CRR(1) <= final_res(31);
        EX1_CRR(2) <= carry_flag;

    end process;

end architecture;