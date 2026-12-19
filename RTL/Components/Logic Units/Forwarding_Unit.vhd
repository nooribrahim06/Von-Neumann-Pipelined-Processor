LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;

-- Forwarding unit (EX1 operand forwarding + load-use stall request).
--
-- Mux select encoding (Rsrc1 / Rsrc2 forwarding MUXes in EX1):
--   "00" ID/EX1 register-file data
--   "01" EX1/EX2.wb_data
--   "10" EX2/MEM.wb_data
--   "11" MEM/WB.wb_data   (after the memtoreg MUX, so it includes loads)
--
-- R0 is a normal, writable register, so there is no "Rdst /= 0" filter.
--
-- SWAP Rd, Rs (Rdst field = Rd, Rsrc1 field = Rs) is issued by the hazard
-- unit as two MOVs, both using the Rsrc1 read port:
--   MOV1 : Rd <- R[Rs]      (SWP_HZ = '0')
--   MOV2 : Rs <- old R[Rd]  (SWP_HZ = '1', carried as ID/EX1.swp_hz)
-- MOV2 must read the value of Rd from BEFORE MOV1, so MOV1's result must
-- not be forwarded into MOV2. MOV1 is always the youngest valid instruction
-- ahead of MOV2 (only bubbles can sit between them, at most one), and it
-- always writes Rd, so it is always the FIRST Rsrc1 match. For MOV2 the
-- first match is therefore skipped and the next older match (or the
-- register-file value read in ID, before MOV1 wrote back) is used.
-- Only the Rsrc1 path is affected: MOV moves the Rsrc1 operand (wb_sel=01).
entity FORWARDING_UNIT is port
    (
        F_D_Rsrc1 : in STD_LOGIC_VECTOR (2 downto 0);  -- IF/ID (after SWAP MUX)
        F_D_Rsrc2 : in STD_LOGIC_VECTOR (2 downto 0);

        D_EX1_Rsrc1 : in STD_LOGIC_VECTOR (2 downto 0);
        D_EX1_Rsrc2 : in STD_LOGIC_VECTOR (2 downto 0);
        D_EX1_Rdst : in STD_LOGIC_VECTOR (2 downto 0);
        D_EX1_swp_hz : in STD_LOGIC;   -- ID/EX1 holds the 2nd MOV of a SWAP

        EX1_EX2_Rdst : in STD_LOGIC_VECTOR (2 downto 0);

        EX2_Mem_Rdst : in STD_LOGIC_VECTOR (2 downto 0);

        Mem_Wb_Rdst : in STD_LOGIC_VECTOR (2 downto 0);

        Ex1_Ex2_wb_en : in STD_LOGIC;  -- reg write
        Ex2_Mem_wb_en : in STD_LOGIC;  -- reg write
        Mem_WB_wb_en : in STD_LOGIC;   -- reg write

        D_Ex1_wb_memtoreg : in STD_LOGIC;  -- memread
        Ex1_Ex2_wb_memtoreg : in STD_LOGIC;  -- memread

        EX1_Rsrc1_Frwrd : out STD_LOGIC_VECTOR (1 downto 0);
        EX1_Rsrc2_Frwrd : out STD_LOGIC_VECTOR (1 downto 0);

        Hazard_Frwrd : out STD_LOGIC  -- stall
    );
end entity;
architecture FORWARD of FORWARDING_UNIT is

    signal m1_s1, m2_s1, m3_s1 : std_logic;  -- Rsrc1 matches EX1/EX2, EX2/MEM, MEM/WB
    signal m1_s2, m2_s2, m3_s2 : std_logic;  -- Rsrc2 matches

begin

    m1_s1 <= '1' when Ex1_Ex2_wb_en = '1' and EX1_EX2_Rdst = D_EX1_Rsrc1 else '0';
    m2_s1 <= '1' when Ex2_Mem_wb_en = '1' and EX2_Mem_Rdst = D_EX1_Rsrc1 else '0';
    m3_s1 <= '1' when Mem_WB_wb_en  = '1' and Mem_Wb_Rdst  = D_EX1_Rsrc1 else '0';

    m1_s2 <= '1' when Ex1_Ex2_wb_en = '1' and EX1_EX2_Rdst = D_EX1_Rsrc2 else '0';
    m2_s2 <= '1' when Ex2_Mem_wb_en = '1' and EX2_Mem_Rdst = D_EX1_Rsrc2 else '0';
    m3_s2 <= '1' when Mem_WB_wb_en  = '1' and Mem_Wb_Rdst  = D_EX1_Rsrc2 else '0';

    -- rsrc1
    process (m1_s1, m2_s1, m3_s1, D_EX1_swp_hz)
    begin
        if D_EX1_swp_hz = '0' then
            -- normal priority: newest result wins
            if m1_s1 = '1' then
                EX1_Rsrc1_Frwrd <= "01";
            elsif m2_s1 = '1' then
                EX1_Rsrc1_Frwrd <= "10";
            elsif m3_s1 = '1' then
                EX1_Rsrc1_Frwrd <= "11";
            else
                EX1_Rsrc1_Frwrd <= "00";
            end if;
        else
            -- 2nd MOV of SWAP: skip the first match (the 1st MOV)
            if m1_s1 = '1' then
                if m2_s1 = '1' then
                    EX1_Rsrc1_Frwrd <= "10";
                elsif m3_s1 = '1' then
                    EX1_Rsrc1_Frwrd <= "11";
                else
                    EX1_Rsrc1_Frwrd <= "00";
                end if;
            elsif m2_s1 = '1' then
                if m3_s1 = '1' then
                    EX1_Rsrc1_Frwrd <= "11";
                else
                    EX1_Rsrc1_Frwrd <= "00";
                end if;
            else
                -- only MEM/WB (the 1st MOV) or nothing matches
                EX1_Rsrc1_Frwrd <= "00";
            end if;
        end if;
    end process;

    -- rsrc2
    EX1_Rsrc2_Frwrd <= "01" when m1_s2 = '1' else
                       "10" when m2_s2 = '1' else
                       "11" when m3_s2 = '1' else
                       "00";

    -- stall :( load (LDD/POP) result is only available from MEM/WB
    Hazard_Frwrd <= '1' when
        ( ((F_D_Rsrc1 = D_EX1_Rdst)   or (F_D_Rsrc2 = D_EX1_Rdst))   and D_Ex1_wb_memtoreg   = '1' ) or
        ( ((F_D_Rsrc1 = EX1_EX2_Rdst) or (F_D_Rsrc2 = EX1_EX2_Rdst)) and Ex1_Ex2_wb_memtoreg = '1' )
        else '0';

end architecture;
