library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

-- Memory unit: the single (Von Neumann) RAM plus the MUXes that share its one
-- port between FETCH and MEM. It is not part of any stage.
--
-- Address MUX (hazard unit address_control):
--   01 -> 0 (reset vector)   10 -> 1 (HWINT vector)   11 -> index + 2 (INT)
--   00 -> MEM stage if it owns the RAM this cycle (mem_use, or the HWINT push),
--         otherwise the fetch PC.
--         MEM-stage address = mem_addr (LDD/STD, MemOp = 1) or stack_addr.
-- Write-data MUX:
--   HWINT push           -> CCR & PC          (fetch PC = next instruction)
--   Pc_Store and INT     -> CCR & (PC + 1)    (EX2/MEM.pc)
--   Pc_Store (CALL)      -> PC + 1
--   otherwise (PUSH/STD) -> EX2/MEM.wb_data
-- mem_wr = EX2/MEM.mem_write OR hazard unit mem_write_control.
entity memory_unit is
    port (
        clk               : in  std_logic;
        -- fetch side
        fetch_pc          : in  std_logic_vector(11 downto 0);
        -- MEM-stage side (EX2/MEM register + stack address from MEM stage)
        mem_addr          : in  std_logic_vector(11 downto 0);
        stack_addr        : in  std_logic_vector(11 downto 0);
        memop             : in  std_logic;
        mem_use           : in  std_logic;
        mem_write         : in  std_logic;
        pc_store          : in  std_logic;
        int_push          : in  std_logic;   -- EX2/MEM.int
        ret_pc            : in  std_logic_vector(11 downto 0);  -- EX2/MEM.pc
        wb_data           : in  std_logic_vector(31 downto 0);  -- EX2/MEM.wb_data
        ccr               : in  std_logic_vector(2 downto 0);
        -- vectors
        int_index         : in  std_logic;   -- EX1/EX2.index (INT is in EX2)
        -- hazard unit
        address_control   : in  std_logic_vector(1 downto 0);
        hwint_hz          : in  std_logic;
        mem_write_control : in  std_logic;
        -- RAM output (valid after the falling edge)
        read_data         : out std_logic_vector(31 downto 0)
    );
end entity memory_unit;

architecture rtl of memory_unit is
    signal address    : std_logic_vector(11 downto 0);
    signal write_data : std_logic_vector(31 downto 0);
    signal wr         : std_logic;
    signal mem_side   : std_logic_vector(11 downto 0);
    signal ret_pc_p1  : std_logic_vector(11 downto 0);
begin
    mem_side  <= mem_addr when memop = '1' else stack_addr;
    ret_pc_p1 <= std_logic_vector(unsigned(ret_pc) + 1);

    process(address_control, mem_use, hwint_hz, mem_side, fetch_pc, int_index)
    begin
        case address_control is
            when ADDR_SEL_RST   => address <= x"000";
            when ADDR_SEL_HWINT => address <= x"001";
            when ADDR_SEL_INT   => address <= "00000000001" & int_index; -- 2 or 3
            when others =>
                if mem_use = '1' or hwint_hz = '1' then
                    address <= mem_side;   -- MEM stage has priority
                else
                    address <= fetch_pc;   -- fetch
                end if;
        end case;
    end process;

    process(hwint_hz, pc_store, int_push, ccr, fetch_pc, ret_pc_p1, wb_data)
    begin
        write_data <= wb_data;
        if hwint_hz = '1' then
            write_data <= (others => '0');
            write_data(PUSH_FLAGS_HI downto PUSH_FLAGS_LO) <= ccr;
            write_data(11 downto 0) <= fetch_pc;
        elsif pc_store = '1' then
            write_data <= (others => '0');
            if int_push = '1' then
                write_data(PUSH_FLAGS_HI downto PUSH_FLAGS_LO) <= ccr;
            end if;
            write_data(11 downto 0) <= ret_pc_p1;
        end if;
    end process;

    wr <= mem_write or mem_write_control;

    ram : entity work.memory
        port map (
            clk          => clk,
            wr           => wr,
            address      => address,
            in_writeData => write_data,
            out_readData => read_data
        );
end architecture rtl;
