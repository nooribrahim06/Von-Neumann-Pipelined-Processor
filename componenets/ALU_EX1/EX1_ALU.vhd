LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.numeric_std.all;

-- Area-optimized EX1 ALU. Same entity, same ports, same results and flags
-- as the original, but built from:
--   * ONE adder for ADD and SUB   (SUB = A + not B + 1)
--   * ONE barrel shifter for SHR and SHL  (SHL = bit-reverse, shift right, bit-reverse)
--   * a small logic unit (pass / NOT / AND) that fits one LUT per bit
Entity EX1_ALU is
    Port (
        ALU_Op      : IN  std_logic_vector(2 DOWNTO 0);
        SRC1        : IN  std_logic_vector(31 DOWNTO 0);
        SRC2        : IN  std_logic_vector(31 DOWNTO 0);
        Ex1_Alu_out : OUT std_logic_vector(31 DOWNTO 0);
        crr_en      : OUT std_logic_vector(2 DOWNTO 0);
        EX1_CRR     : OUT std_logic_vector(2 DOWNTO 0)
    );
end entity;

architecture Alu of EX1_ALU is
    signal is_sub  : std_logic;
    signal b_eff   : unsigned(31 downto 0);
    signal add_res : unsigned(33 downto 0);   -- bit0 junk, 32..1 sum, 33 carry out
    signal rev1    : std_logic_vector(31 downto 0);
    signal sh_in   : unsigned(32 downto 0);
    signal sh_out  : unsigned(32 downto 0);
    signal shl_res : std_logic_vector(31 downto 0);
    signal logic_r : std_logic_vector(31 downto 0);
    signal res     : std_logic_vector(31 downto 0);
    signal cflag   : std_logic;
begin
    ------------------------------------------------------------------
    -- Shared adder / subtractor ("010" = ADD, "011" = SUB)
    -- The extra low bit carries the +1 for SUB into the same carry chain.
    ------------------------------------------------------------------
    is_sub  <= ALU_Op(0);
    b_eff   <= unsigned(SRC2) when is_sub = '0' else unsigned(not SRC2);
    add_res <= ('0' & unsigned(SRC1) & '1') + ('0' & b_eff & is_sub);

    ------------------------------------------------------------------
    -- Shared shifter ("101" = SHR, "110" = SHL)
    -- 33-bit right shift of (X & '0'):
    --   SHR: X = SRC1          -> result = sh_out(32 downto 1)
    --   SHL: X = reverse(SRC1) -> result = reverse(sh_out), carry = sh_out(0)
    ------------------------------------------------------------------
    gen_rev : for i in 0 to 31 generate
        rev1(i)    <= SRC1(31 - i);
        shl_res(i) <= sh_out(32 - i);
    end generate;

    sh_in  <= unsigned(rev1 & '0') when ALU_Op(1) = '1' else unsigned(SRC1 & '0');
    sh_out <= shift_right(sh_in, to_integer(unsigned(SRC2(4 downto 0))));

    ------------------------------------------------------------------
    -- Logic unit: 5 inputs per bit (3 op bits, a, b) -> one LUT per bit
    ------------------------------------------------------------------
    with ALU_Op select logic_r <=
        SRC1             when "000",
        not SRC1         when "001",
        SRC1 and SRC2    when "100",
        (others => '0')  when others;

    ------------------------------------------------------------------
    -- Result select, carry, flag enables
    ------------------------------------------------------------------
    with ALU_Op select res <=
        std_logic_vector(add_res(32 downto 1)) when "010" | "011",
        std_logic_vector(sh_out(32 downto 1))  when "101",
        shl_res                                when "110",
        logic_r                                when others;

    with ALU_Op select cflag <=
        add_res(33)     when "010",   -- ADD: carry out
        not add_res(33) when "011",   -- SUB: borrow (same as original)
        sh_out(0)       when "110",   -- SHL: last bit shifted out
        '0'             when others;

    with ALU_Op select crr_en <=
        "011" when "001" | "100" | "101",
        "111" when "010" | "011" | "110",
        "000" when others;

    Ex1_Alu_out <= res;
    EX1_CRR(0)  <= '1' when res = x"00000000" else '0';
    EX1_CRR(1)  <= res(31);
    EX1_CRR(2)  <= cflag;
end architecture;