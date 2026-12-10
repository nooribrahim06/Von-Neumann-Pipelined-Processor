library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity memory_tb is
end memory_tb;

architecture test of memory_tb is
    signal clk          : std_logic := '0';
    signal wr           : std_logic := '0';
    signal address      : std_logic_vector(11 downto 0) := (others => '0');
    signal in_writeData : std_logic_vector(31 downto 0) := (others => '0');
    signal out_readData : std_logic_vector(31 downto 0);
    signal finished     : boolean := false;

    -- Unique, address-dependent pattern with a mix of zero and one bits.
    function pattern(a : natural) return std_logic_vector is
    begin
        return x"A5A55000" xor std_logic_vector(to_unsigned(a, 32));
    end function;
begin
    DUT : entity work.memory
        port map (
            clk          => clk,
            wr           => wr,
            address      => address,
            in_writeData => in_writeData,
            out_readData => out_readData
        );

    -- 10 ns period. Stop automatically when the tests finish.
    clk <= not clk after 5 ns when not finished else '0';

    process
        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns; -- allow DUT signal assignments to settle
        end procedure;

        procedure write_word(a : natural; d : std_logic_vector(31 downto 0)) is
        begin
            wr <= '1';
            address <= std_logic_vector(to_unsigned(a, address'length));
            in_writeData <= d;
            tick;
            -- no_rw_check: never assert read output following a write edge.
        end procedure;

        procedure read_check(a : natural; expected : std_logic_vector(31 downto 0);
                             test_name : string) is
        begin
            wr <= '0';
            address <= std_logic_vector(to_unsigned(a, address'length));
            tick;
            assert out_readData = expected
                report test_name & " FAILED at address " & integer'image(a)
                severity failure;
        end procedure;

        variable walking : std_logic_vector(31 downto 0);
    begin
        -- TEST 1: Write at address 5.
        report "TEST 1: Write address 5" severity note;
        write_word(5, x"000000AA");

        -- TEST 2: Write at address 10 on the immediately following edge.
        report "TEST 2: Back-to-back write, address 10" severity note;
        write_word(10, x"12345678");

        -- TEST 3: Read the first word (also checks address independence).
        report "TEST 3: Read address 5" severity note;
        read_check(5, x"000000AA", "TEST 3");

        -- TEST 4: Changing the address between edges must not change the output.
        report "TEST 4: Synchronous read timing" severity note;
        address <= x"00A";
        wait for 2 ns;
        assert out_readData = x"000000AA"
            report "TEST 4 FAILED: Asynchronous read" severity failure;
        wait until falling_edge(clk);
        wait for 1 ns;
        assert out_readData = x"000000AA"
            report "TEST 4 FAILED: Output changed at falling edge" severity failure;
        tick;
        assert out_readData = x"12345678"
            report "TEST 4 FAILED: Incorrect read at rising edge" severity failure;

        -- TEST 5: Overwrite address 5.
        report "TEST 5: Overwrite" severity note;
        write_word(5, x"FFFFFFFF");
        read_check(5, x"FFFFFFFF", "TEST 5");

        -- TEST 6: First memory location.
        report "TEST 6: Address 0" severity note;
        write_word(0, x"00000010");
        read_check(0, x"00000010", "TEST 6");

        -- TEST 7: Last memory location.
        report "TEST 7: Address 4095" severity note;
        write_word(4095, x"ABCDEF12");
        read_check(4095, x"ABCDEF12", "TEST 7");

        -- TEST 8: Write data must have no effect when wr = 0.
        report "TEST 8: Write disabled and previous data preserved" severity note;
        in_writeData <= x"00000000";
        read_check(10, x"12345678", "TEST 8");
        read_check(10, x"12345678", "TEST 8 repeat");
        read_check(5, x"FFFFFFFF", "TEST 8 address independence");

        -- TEST 9: A write-enable pulse spanning only a falling edge must not write.
        report "TEST 9: No write between rising edges" severity note;
        wr <= '1';
        address <= x"00A";
        in_writeData <= x"DEADBEEF";
        wait until falling_edge(clk);
        wait for 1 ns;
        wr <= '0';
        read_check(10, x"12345678", "TEST 9");

        -- TEST 10: Consecutive reads, no idle cycles.
        report "TEST 10: Back-to-back reads" severity note;
        read_check(0, x"00000010", "TEST 10");
        read_check(4095, x"ABCDEF12", "TEST 10");
        read_check(5, x"FFFFFFFF", "TEST 10");
        read_check(10, x"12345678", "TEST 10");

        -- TEST 11: Alternate writes and reads; verify unrelated words survive.
        report "TEST 11: Alternating reads and writes" severity note;
        write_word(100, x"AAAAAAAA");
        read_check(100, x"AAAAAAAA", "TEST 11");
        write_word(101, x"55555555");
        read_check(100, x"AAAAAAAA", "TEST 11");
        read_check(101, x"55555555", "TEST 11");
        write_word(100, x"00000000");
        read_check(100, x"00000000", "TEST 11");
        read_check(101, x"55555555", "TEST 11");

        -- TEST 12: Each of the 32 data bits can independently hold zero and one.
        report "TEST 12: Walking ones and zeros" severity note;
        for b in 0 to 31 loop
            walking := (others => '0');
            walking(b) := '1';
            write_word(200, walking);
            read_check(200, walking, "TEST 12 walking one bit " & integer'image(b));
            write_word(200, not walking);
            read_check(200, not walking, "TEST 12 walking zero bit " & integer'image(b));
        end loop;

        -- TEST 13: Write every location, then read all of them back.
        -- Unique values detect unintended address aliasing and data corruption.
        report "TEST 13: Full 4096-word sweep" severity note;
        for a in 0 to 4095 loop
            write_word(a, pattern(a));
        end loop;
        for a in 0 to 4095 loop
            read_check(a, pattern(a), "TEST 13");
        end loop;

        -- TEST 14: Overwrite the whole RAM with complementary patterns,
        -- then check each word in reverse order. Every data bit is flipped.
        report "TEST 14: Full complementary sweep" severity note;
        for a in 0 to 4095 loop
            write_word(a, not pattern(a));
        end loop;
        for a in 4095 downto 0 loop
            read_check(a, not pattern(a), "TEST 14");
        end loop;

        report "PASS: ALL 14 RAM FUNCTIONAL TESTS PASSED" severity note;
        finished <= true;
        wait;
    end process;
end test;
