library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

entity tb_control_unit is
end entity tb_control_unit;

architecture test of tb_control_unit is

    signal opcode   : opcode_t := (others => '0');
    signal index_in : std_logic := '0';

    signal n_ex1, c_ex1 : ex1_ctrl_t;
    signal n_ex2, c_ex2 : ex2_ctrl_t;
    signal n_mem, c_mem : mem_ctrl_t;
    signal n_wb,  c_wb  : wb_ctrl_t;

    subtype control_word_t is std_logic_vector(24 downto 0);

    type table_t is array (0 to 31) of control_word_t;

    -- Independent golden reference:
    -- EX1 & EX2 & MEM & WB
    -- INT index initially 0.

    constant GOLDEN : table_t := (
         0 => "0000000000000000000000000", -- NOP
         1 => "0000000000000000100000000", -- HLT
         2 => "0000000000000000001101001", -- POP
         3 => "0000000000000011001100000", -- RTI
         4 => "0000100000000000000000001", -- ADD
         5 => "0000110000000000000000000", -- CMP
         6 => "0001000000000000000000001", -- AND
         7 => "1000000000000000000000000", -- SETC
         8 => "0000000101100000000000000", -- JC
         9 => "0000000100100000000000000", -- JZ
        10 => "0010000100000000000011001", -- LDD
        11 => "0000000000000010001100000", -- RET
        12 => "0001100100000000000000001", -- SHL
        13 => "0000110000000000000000001", -- SUB
        14 => "0001010100000000000000001", -- SHR
        15 => "0000010000000000000000001", -- NOT
        16 => "0010000000000000010000000", -- OUT
        17 => "0000000000000000000000000", -- RES
        18 => "0010000000000000001000100", -- PUSH
        19 => "0000000010000100001000100", -- INT
        20 => "0010000000000000000000001", -- MOV
        21 => "0000000000000000000000000", -- RES
        22 => "0010000000000000000000011", -- SWAP
        23 => "0000000000000000000000000", -- RES
        24 => "0000000101000000000000000", -- JN
        25 => "0000000100001000000000000", -- JMP
        26 => "0010000100000000000010100", -- STD
        27 => "0000000100001100001000100", -- CALL
        28 => "0000100100000000000000001", -- IADD
        29 => "0000101000000000000000001", -- INC
        30 => "0110000100000000000000001", -- LDM
        31 => "0100000000000000000000001"  -- IN
    );

begin

    -- Normal Control Unit
    normal_dut : entity work.cu_normal(rtl)
        port map (
            opcode,
            index_in,
            n_ex1,
            n_ex2,
            n_mem,
            n_wb
        );

    -- Cascaded Control Unit
    cascaded_dut : entity work.cu_cascaded(rtl)
        port map (
            opcode,
            index_in,
            c_ex1,
            c_ex2,
            c_mem,
            c_wb
        );

    stimulus : process

        variable expected      : control_word_t;
        variable normal_word   : control_word_t;
        variable cascaded_word : control_word_t;

        variable failures : natural := 0;
        variable tests    : natural := 0;

    begin

        for op in 0 to 31 loop
            for idx in 0 to 1 loop

                -- Apply opcode
                opcode <= std_logic_vector(
                    to_unsigned(op, OPCODE_WIDTH)
                );

                -- Apply interrupt index
                if idx = 0 then
                    index_in <= '0';
                else
                    index_in <= '1';
                end if;

                -- Get expected control word
                expected := GOLDEN(op);

                -- Handle INT index
                if op = 19 and idx = 1 then
                    expected(8 + EX2_INDEX) := '1';
                end if;

                -- Allow combinational logic to settle
                wait for 10 ns;

                -- Pack normal CU outputs
                normal_word(24 downto 17) := n_ex1;
                normal_word(16 downto 8)  := n_ex2;
                normal_word(7 downto 2)   := n_mem;
                normal_word(1 downto 0)   := n_wb;

                -- Pack cascaded CU outputs
                cascaded_word(24 downto 17) := c_ex1;
                cascaded_word(16 downto 8)  := c_ex2;
                cascaded_word(7 downto 2)   := c_mem;
                cascaded_word(1 downto 0)   := c_wb;

                tests := tests + 1;

                -- Test 1: Normal CU vs golden reference
                if normal_word /= expected then

                    failures := failures + 1;

                    report "Normal mismatch: opcode=" &
                           integer'image(op) &
                           " index=" &
                           integer'image(idx)
                           severity error;

                end if;

                -- Test 2: Cascaded CU vs golden reference
                if cascaded_word /= expected then

                    failures := failures + 1;

                    report "Cascaded mismatch: opcode=" &
                           integer'image(op) &
                           " index=" &
                           integer'image(idx)
                           severity error;

                end if;

                -- Test 3: Normal CU vs Cascaded CU
                if normal_word /= cascaded_word then

                    failures := failures + 1;

                    report "Decoder equivalence mismatch: opcode=" &
                           integer'image(op) &
                           " index=" &
                           integer'image(idx)
                           severity error;

                end if;

            end loop;
        end loop;

        -- Final verification summary
        report "Total test combinations: " &
               integer'image(tests)
               severity note;

        report "Total mismatches: " &
               integer'image(failures)
               severity note;

        assert failures = 0
            report "FAIL: " &
                   integer'image(failures) &
                   " mismatches"
            severity failure;

        if failures = 0 then

            report "PASS: both decoders match all 64 opcode/index combinations."
                severity note;

        end if;

        wait;

    end process;

end architecture test;
