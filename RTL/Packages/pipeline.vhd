library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Pipeline register contents, following "Arch Design-New Diagram".
-- Control fields are grouped like the control unit (EX1 / EX2 / MEM / WB).
package pipeline_pkg is

    ---------------------------------------------------------------------------
    -- 1. IF/ID : PC | Instruction                                   (28 bits)
    ---------------------------------------------------------------------------
    type if_id_reg is record
        pc    : std_logic_vector(11 downto 0);
        -- instruction(31:16) of the fetched 32-bit word:
        -- opcode(15:11) Rdst(10:8) Rsrc1(7:5) Rsrc2(4:2) unused(1) index(0).
        -- The Imm/offset word is NOT stored here: it goes from RAM read_data
        -- straight into ID/EX1.imm, and its upper half (all zeros) decodes
        -- as a NOP when it passes through IF/ID.
        instr : std_logic_vector(15 downto 0);
    end record;

    constant IF_ID_FLUSH : if_id_reg := (
        pc    => (others => '0'),
        instr => (others => '0')
    );

    ---------------------------------------------------------------------------
    -- 2. ID/EX1 : WB | MEM | EX2 | EX1 | Rdst | Rsrc1 | Rsrc2 | PC |
    --             Rsrc1_data | Rsrc2_data | Imm/offset(16) | swp_hz
    ---------------------------------------------------------------------------
    type id_ex1_reg is record
        -- Datapath signals
        pc         : std_logic_vector(11 downto 0);
        Rsrc1_data : std_logic_vector(31 downto 0);
        Rsrc2_data : std_logic_vector(31 downto 0);
        imm        : std_logic_vector(15 downto 0);
        Rsrc1      : std_logic_vector(2 downto 0);
        Rsrc2      : std_logic_vector(2 downto 0);
        Rdst       : std_logic_vector(2 downto 0);
        -- '1' = this is the 2nd MOV of a split SWAP (SWP_HZ was '1' in ID).
        -- The forwarding unit must not forward the 1st MOV's result into it.
        swp_hz     : std_logic;
        -- '1' = branch predicted taken in ID (dynamic predictor only)
        pred       : std_logic;
        -- EX1 Control
        setc      : std_logic;
        wb_sel    : std_logic_vector(1 downto 0);
        alu_op    : std_logic_vector(2 downto 0);
        inc       : std_logic;
        has_imm   : std_logic;
        -- EX2 Control
        jtype     : std_logic_vector(1 downto 0);
        index     : std_logic;
        jmp_call  : std_logic;
        -- MEM Control
        memtoreg  : std_logic;
        out_sig   : std_logic;
        stackop   : std_logic_vector(1 downto 0);
        memop     : std_logic;
        int       : std_logic;
        mem_write : std_logic;
        pc_store  : std_logic;
        mem_use   : std_logic;
        ret       : std_logic;
        rti       : std_logic;
        hlt       : std_logic;
        -- WB Control
        wb_en     : std_logic;
    end record;

    constant ID_EX1_FLUSH : id_ex1_reg := (
        pc         => (others => '0'),
        Rsrc1_data => (others => '0'),
        Rsrc2_data => (others => '0'),
        imm        => (others => '0'),
        Rsrc1      => (others => '0'),
        Rsrc2      => (others => '0'),
        Rdst       => (others => '0'),
        swp_hz     => '0',
        pred       => '0',
        setc       => '0',
        wb_sel     => (others => '0'),
        alu_op     => (others => '0'),
        inc        => '0',
        has_imm    => '0',
        jtype      => (others => '0'),
        index      => '0',
        jmp_call   => '0',
        memtoreg   => '0',
        out_sig    => '0',
        stackop    => (others => '0'),
        memop      => '0',
        int        => '0',
        mem_write  => '0',
        pc_store   => '0',
        mem_use    => '0',
        ret        => '0',
        rti        => '0',
        hlt        => '0',
        wb_en      => '0'
    );

    ---------------------------------------------------------------------------
    -- 3. EX1/EX2 : WB | MEM | EX2 | Rdst | C N Z | PC | Rsrc2_data |
    --              wb_data | Imm/offset(32, sign-extended)
    ---------------------------------------------------------------------------
    type ex1_ex2_reg is record
        -- Datapath signals
        pc         : std_logic_vector(11 downto 0);
        wb_data    : std_logic_vector(31 downto 0);
        imm        : std_logic_vector(31 downto 0);
        Rdst       : std_logic_vector(2 downto 0);
        Rsrc2_data : std_logic_vector(31 downto 0);  -- LDD/STD base (EX2 ADD)
        CCR        : std_logic_vector(2 downto 0);   -- (2)=C (1)=N (0)=Z
        pred       : std_logic;                      -- predicted taken in ID
        -- EX2 Control
        jtype     : std_logic_vector(1 downto 0);
        index     : std_logic;
        jmp_call  : std_logic;
        -- MEM Control
        memtoreg  : std_logic;
        out_sig   : std_logic;
        stackop   : std_logic_vector(1 downto 0);
        memop     : std_logic;
        int       : std_logic;
        mem_write : std_logic;
        pc_store  : std_logic;
        mem_use   : std_logic;
        ret       : std_logic;
        rti       : std_logic;
        hlt       : std_logic;
        -- WB Control
        wb_en     : std_logic;
    end record;

    constant EX1_EX2_FLUSH : ex1_ex2_reg := (
        pc         => (others => '0'),
        wb_data    => (others => '0'),
        imm        => (others => '0'),
        Rdst       => (others => '0'),
        Rsrc2_data => (others => '0'),
        CCR        => (others => '0'),
        pred       => '0',
        jtype      => (others => '0'),
        index      => '0',
        jmp_call   => '0',
        memtoreg   => '0',
        out_sig    => '0',
        stackop    => (others => '0'),
        memop      => '0',
        int        => '0',
        mem_write  => '0',
        pc_store   => '0',
        mem_use    => '0',
        ret        => '0',
        rti        => '0',
        hlt        => '0',
        wb_en      => '0'
    );

    ---------------------------------------------------------------------------
    -- 4. EX2/MEM : WB | MEM | Rdst | PC | wb_data | mem_address
    ---------------------------------------------------------------------------
    type ex2_mem_reg is record
        -- Datapath signals
        pc         : std_logic_vector(11 downto 0);  -- return address source
        wb_data    : std_logic_vector(31 downto 0);
        mem_addr   : std_logic_vector(11 downto 0);  -- 12-bit RAM address
        Rdst       : std_logic_vector(2 downto 0);
        -- MEM Control
        memtoreg   : std_logic;
        out_sig    : std_logic;
        stackop    : std_logic_vector(1 downto 0);
        memop      : std_logic;
        int        : std_logic;
        mem_write  : std_logic;
        pc_store   : std_logic;
        mem_use    : std_logic;
        ret        : std_logic;
        rti        : std_logic;
        hlt        : std_logic;
        -- WB Control
        wb_en      : std_logic;
    end record;

    constant EX2_MEM_FLUSH : ex2_mem_reg := (
        pc         => (others => '0'),
        wb_data    => (others => '0'),
        mem_addr   => (others => '0'),
        Rdst       => (others => '0'),
        memtoreg   => '0',
        out_sig    => '0',
        stackop    => (others => '0'),
        memop      => '0',
        int        => '0',
        mem_write  => '0',
        pc_store   => '0',
        mem_use    => '0',
        ret        => '0',
        rti        => '0',
        hlt        => '0',
        wb_en      => '0'
    );

    ---------------------------------------------------------------------------
    -- 5. MEM/WB : WB | Rdst | wb_data (after the memtoreg MUX)      (36 bits)
    ---------------------------------------------------------------------------
    type mem_wb_reg is record
        -- Datapath signals
        wb_data    : std_logic_vector(31 downto 0);
        Rdst       : std_logic_vector(2 downto 0);
        -- WB Control
        wb_en      : std_logic;
    end record;

    constant MEM_WB_FLUSH : mem_wb_reg := (
        wb_data    => (others => '0'),
        Rdst       => (others => '0'),
        wb_en      => '0'
    );

end package pipeline_pkg;
