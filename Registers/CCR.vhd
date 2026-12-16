LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;
-- Condition code register (EX1). Bit order: (2)=C (1)=N (0)=Z.
-- CCR_Out = next value, latched into EX1/EX2 C/N/Z for the branch in EX2.
entity CCr_reg is 
    port (
        Mem_CCr : IN STD_LOGIC_VECTOR (2 downto 0);    -- flags popped by RTI
        Alu1_CCr : IN STD_LOGIC_VECTOR (2 downto 0);
        Alu1_CCr_en : IN STD_LOGIC_VECTOR (2 downto 0);
        setc : in STD_LOGIC;
        jmp_type : in STD_LOGIC_VECTOR (1 downto 0);   -- EX1/EX2.jtype
        jmp_res : in STD_LOGIC;                        -- taken branch in EX2
        -- '1' when the instruction now in EX1 will NOT advance into EX1/EX2
        -- (EX2 holds a taken branch / INT / RET / RTI / HLT, or EX1 is stalled).
        -- Drive with: Hazard_Unit flush(2) or stall(2).
        -- Its ALU/SETC flag update is then blocked (wrong-path or repeated op).
        ex1_squash : in STD_LOGIC;
        alu_mem_sel : in STD_LOGIC; -- zero alu one mem
        clk : in STD_LOGIC;
        rst : in STD_LOGIC;
        CCR_Out : out STD_LOGIC_VECTOR (2 downto 0)
    );
end entity;
architecture CCR_arch of CCr_reg is
signal CCR , CCR_next : STD_LOGIC_VECTOR (2 downto 0) := "000";
begin
    process (mem_ccr , alu1_ccr , alu1_ccr_en , setc , jmp_type , jmp_res , ex1_squash , alu_mem_sel , CCR)
    variable flags : STD_LOGIC_VECTOR ( 2 downto 0 );
    begin
        flags := CCR;
        if alu_mem_sel = '1' then
            flags := Mem_CCr;
        else
            if ex1_squash = '0' then
                for i in 0 to 2 loop
                    if Alu1_CCr_en(i) = '1' then
                        flags(i) := Alu1_CCr(i);
                    end if;
                end loop;
                if setc = '1' then
                    flags(2) := '1';
                end if;
            end if;
            -- a taken conditional branch clears the flag it tested
            if jmp_res = '1' then
                if jmp_type = "01" then
                    flags(0) := '0';
                elsif jmp_type = "10" then
                    flags(1) := '0';
                elsif jmp_type = "11" then
                    flags(2) := '0';
                end if;
            end if;
        end if;
        CCR_next <= flags;
    end process;
    process (Clk , rst)
    begin
        if rst = '1' then
            CCR <= "000";

        elsif rising_edge(clk) then
            CCR <= CCR_next;
        end if;
    end process;
    ccr_out <= ccr_next;
end architecture;
