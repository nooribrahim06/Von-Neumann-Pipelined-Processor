library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity Hazard_Unit is
    port (
        clk               : in  std_logic;
        rst               : in  std_logic;
        SWP               : in  std_logic; -- from ID (Control Unit)
        has_imm           : in  std_logic; -- from ID (Control Unit)
        INT               : in  std_logic; -- EX1/EX2.int (MEM group, seen in EX2)
        RET               : in  std_logic; -- EX1/EX2.ret
        RTI               : in  std_logic; -- EX1/EX2.rti
        HLT               : in  std_logic; -- EX1/EX2.hlt
        jmp_result        : in  std_logic; -- from EX2
        forward_stall     : in  std_logic; -- from Forwarding Unit (ID/EX1)
        mem_use           : in  std_logic; -- from MEM (EX2/MEM)
        HWINT             : in  std_logic; -- external INTR.IN
        predict_taken     : in  std_logic; -- branch predictor: branch in ID predicted taken
        HWINT_HZ          : out std_logic; -- drives MEM stack/PC-write muxes
        predict_used      : out std_logic; -- PC <= predicted target this cycle (-> ID/EX1.pred)
        PC_Control        : out std_logic_vector(1 downto 0);
        address_control    : out std_logic_vector(1 downto 0);
        mem_write_control : out std_logic;
        SWP_HZ            : out std_logic; -- '1' = issue 2nd MOV of SWAP (also -> ID/EX1.swp_hz)
        flush             : out std_logic_vector(0 to 4); -- 0:IF/ID .. 4:MEM/WB
        stall             : out std_logic_vector(0 to 4)  -- 0:IF/ID .. 4:MEM/WB
    );
end entity;

architecture Behavioral of Hazard_Unit is

    -- PC_Control encodings
    constant PC_NEXT    : std_logic_vector(1 downto 0) := "00"; -- PC + 1
    constant PC_HOLD    : std_logic_vector(1 downto 0) := "01"; -- Stall PC
    constant PC_IMM     : std_logic_vector(1 downto 0) := "10"; -- Branch/JMP/CALL imm
    constant PC_MEM     : std_logic_vector(1 downto 0) := "11"; -- Memory.dout

    -- address_control encodings
    constant ADDR_DEF   : std_logic_vector(1 downto 0) := "00"; -- Normal (PC/MEM/SP mux)
    constant ADDR_RST   : std_logic_vector(1 downto 0) := "01"; -- M[0]
    constant ADDR_HWINT : std_logic_vector(1 downto 0) := "10"; -- M[1]
    constant ADDR_INT   : std_logic_vector(1 downto 0) := "11"; -- M[index + 2]

    type state_t is (
        S_RST_LOAD,    -- Read M[0] into PC after reset releases
        S_NORMAL,      -- Normal pipelined execution
        S_INT_MEM,     -- 2nd cycle of SW INT (pushing PC+1 in MEM)
        S_RET_MEM,     -- 2nd cycle of RET/RTI (popping PC in MEM)
        S_HWINT_DRAIN, -- Draining in-flight instructions for HWINT
        S_HWINT_PUSH,  -- Pushing PC to X[SP] for HWINT
        S_HWINT_VEC,   -- Loading PC <= M[1] for HWINT
        S_HALTED       -- Frozen by HLT until reset
    );

    signal state_reg, state_next           : state_t;
    signal swp_active, swp_active_next     : std_logic;
    signal drain_cnt, drain_cnt_next       : unsigned(1 downto 0);
    signal hwint_prev                      : std_logic := '0';
    signal hwint_pending                   : std_logic;
    signal hwint_rise                      : std_logic;

begin

    -- SWP_HZ comes straight from a register. Making it depend on the priority
    -- tree (forward_stall) formed a combinational loop:
    --   SWP_HZ -> ID SWAP MUX -> F_D_Rsrc1 -> Forwarding Unit -> forward_stall -> SWP_HZ
    -- swp_active is '1' only in the cycle after SWAP cycle 1, when IF/ID still
    -- holds the SWAP. If that cycle is stalled/flushed, ID/EX1 gets a bubble
    -- anyway, so driving SWP_HZ from swp_active alone is always safe.
    SWP_HZ <= swp_active;

    -- Rising-edge detector so a multi-cycle HWINT pulse only fires once
    hwint_rise <= HWINT and (not hwint_prev);

    -- hwint_prev is NOT reset: it keeps sampling INTR.IN while rst = '1', so
    -- a line that is already high during reset is not mistaken for a new edge,
    -- while a real edge in the first cycle after reset is still detected.
    process(clk)
    begin
        if rising_edge(clk) then
            hwint_prev <= HWINT;
        end if;
    end process;

    ----------------------------------------------------------------------------
    -- 1. Sequential State & Edge-Latch Process
    ----------------------------------------------------------------------------
    process(clk, rst)
    begin
        if rst = '1' then
            state_reg     <= S_RST_LOAD;
            swp_active    <= '0';
            drain_cnt     <= "11"; -- 3 (4 drain cycles: 3, 2, 1, 0)
            hwint_pending <= '0';
        elsif rising_edge(clk) then
            state_reg  <= state_next;
            swp_active <= swp_active_next;
            drain_cnt  <= drain_cnt_next;

            -- Latch HWINT edge until serviced; ignore once HALTED.
            -- A new edge has priority over the clear in S_HWINT_PUSH, so an
            -- interrupt arriving while the previous one is being pushed is
            -- kept and serviced after the vector load (not lost).
            if hwint_rise = '1' and state_reg /= S_HALTED then
                hwint_pending <= '1';
            elsif state_reg = S_HWINT_PUSH then
                hwint_pending <= '0';
            end if;
        end if;
    end process;

    ----------------------------------------------------------------------------
    -- 2. Combinational Next-State & Hazard Priority Process (Latch-Free)
    ----------------------------------------------------------------------------
    process(state_reg, swp_active, drain_cnt, hwint_pending, hwint_rise,
            SWP, has_imm, INT, RET, RTI, HLT, jmp_result, forward_stall, mem_use,
            predict_taken)
        variable draining : boolean;
        variable hw_req   : std_logic;
    begin
        -- Safe defaults (prevents any inferred latches)
        state_next        <= state_reg;
        swp_active_next   <= swp_active;
        drain_cnt_next    <= drain_cnt;
        HWINT_HZ          <= '0';
        predict_used      <= '0';
        PC_Control        <= PC_NEXT;
        address_control    <= ADDR_DEF;
        mem_write_control <= '0';
        flush             <= (others => '0');
        stall             <= (others => '0');

        hw_req   := hwint_pending or hwint_rise;
        draining := (state_reg = S_HWINT_DRAIN) or
                    (state_reg = S_NORMAL and hw_req = '1');

        case state_reg is

            --------------------------------------------------------------------
            -- RESET: M[0] -> PC (works for both 1-cycle and multi-cycle rst)
            --------------------------------------------------------------------
            when S_RST_LOAD =>
                address_control  <= ADDR_RST; -- M[0] read on falling edge
                PC_Control      <= PC_MEM;   -- PC <= M[0] on next rising edge
                flush           <= "11111";
                swp_active_next <= '0';
                drain_cnt_next  <= "11";
                state_next      <= S_NORMAL;

            --------------------------------------------------------------------
            -- HALTED: Hold HLT in EX2/MEM; let older MEM/WB finish; ignore HWINT
            --------------------------------------------------------------------
            when S_HALTED =>
                PC_Control      <= PC_HOLD;
                flush(0 to 2)   <= "111";
                stall(3)        <= '1'; -- Freeze EX2/MEM so HLT stays parked
                swp_active_next <= '0';
                state_next      <= S_HALTED;

            --------------------------------------------------------------------
            -- SW INT (Cycle 2 in MEM): MEM pushes PC+1; PC already holds M[idx+2]
            --------------------------------------------------------------------
            when S_INT_MEM =>
                address_control  <= ADDR_DEF; -- MEM uses SP to push PC+1
                PC_Control      <= PC_HOLD;  -- Preserve M[index + 2]
                flush(0)        <= '1';
                swp_active_next <= '0';
                if hw_req = '1' then
                    -- Pipeline behind INT is already flushed; service HWINT next
                    state_next <= S_HWINT_PUSH;
                else
                    state_next <= S_NORMAL;
                end if;

            --------------------------------------------------------------------
            -- RET / RTI (Cycle 2 in MEM): MEM reads X[SP+1] -> PC
            --------------------------------------------------------------------
            when S_RET_MEM =>
                address_control  <= ADDR_DEF; -- MEM puts SP+1 on RAM address
                PC_Control      <= PC_MEM;   -- PC <= X[SP+1] on rising edge
                flush(0)        <= '1';
                swp_active_next <= '0';
                if hw_req = '1' then
                    -- Pipeline behind RET/RTI is empty; push popped PC next
                    state_next <= S_HWINT_PUSH;
                else
                    state_next <= S_NORMAL;
                end if;

            --------------------------------------------------------------------
            -- HWINT (Push PC to stack after pipeline finishes draining)
            --------------------------------------------------------------------
            when S_HWINT_PUSH =>
                HWINT_HZ          <= '1';      -- Select SP & PC as write data
                mem_write_control <= '1';      -- Write PC to X[SP], SP--
                address_control    <= ADDR_DEF;
                PC_Control        <= PC_HOLD;
                flush(0)          <= '1';
                swp_active_next   <= '0';
                state_next        <= S_HWINT_VEC;

            --------------------------------------------------------------------
            -- HWINT (Load PC <= M[1] and resume)
            --------------------------------------------------------------------
            when S_HWINT_VEC =>
                address_control  <= ADDR_HWINT; -- Address 1
                PC_Control      <= PC_MEM;     -- PC <= M[1]
                flush(0)        <= '1';
                swp_active_next <= '0';
                drain_cnt_next  <= "11";
                state_next      <= S_NORMAL;

            --------------------------------------------------------------------
            -- NORMAL & HWINT_DRAIN (Unified Priority Tree: MEM -> EX2 -> ID)
            --------------------------------------------------------------------
            when S_NORMAL | S_HWINT_DRAIN =>

                -- 1. SW INT in EX2
                if INT = '1' then
                    if mem_use = '1' then
                        -- Corner case: RAM collision (MEM op + INT in EX2)
                        -- MEM wins RAM this cycle; hold INT in EX2 for 1 cycle
                        address_control <= ADDR_DEF;
                        PC_Control     <= PC_HOLD;
                        stall(0 to 2)  <= "111";
                        flush(3)       <= '1';
                        if draining then
                            state_next     <= S_HWINT_DRAIN;
                            drain_cnt_next <= drain_cnt; -- Pause drain
                        end if;
                    else
                        -- Read M[index + 2] now; push PC+1 next cycle in S_INT_MEM
                        address_control  <= ADDR_INT;
                        PC_Control      <= PC_MEM;
                        flush(0 to 2)   <= "111";
                        swp_active_next <= '0';
                        state_next      <= S_INT_MEM;
                    end if;

                -- 2. HLT in EX2 (overrides branches/ID hazards & HWINT)
                elsif HLT = '1' then
                    PC_Control      <= PC_HOLD;
                    flush(0 to 2)   <= "111";
                    swp_active_next <= '0';
                    state_next      <= S_HALTED;

                -- 3. RET / RTI in EX2 (flush behind it, pop PC next cycle in MEM)
                elsif (RET = '1') or (RTI = '1') then
                    PC_Control      <= PC_HOLD;
                    flush(0 to 2)   <= "111";
                    swp_active_next <= '0';
                    state_next      <= S_RET_MEM;

                -- 4. Taken Branch / JMP / CALL in EX2 (static version), or a
                --    mispredicted branch (dynamic version: jmp_result is the
                --    predictor's redirect, PC_IMM loads its corrected target)
                --    No RAM conflict with mem_use (PC loads imm, not RAM)
                elsif jmp_result = '1' then
                    PC_Control      <= PC_IMM;
                    flush(0 to 2)   <= "111";
                    swp_active_next <= '0';
                    if draining then
                        -- Older stages flushed; only this EX2 op (e.g. CALL)
                        -- needs 1 more cycle in MEM before S_HWINT_PUSH
                        state_next     <= S_HWINT_DRAIN;
                        drain_cnt_next <= "00";
                    end if;

                -- 5. Load-use stall OR (mem_use + 2-word has_imm in ID)
                --    Beats SWP Cycle 1 and prevents mem_use from flushing IF/ID
                elsif (forward_stall = '1') or (mem_use = '1' and has_imm = '1') then
                    PC_Control <= PC_HOLD;
                    stall(0)   <= '1'; -- Keep consumer / has_imm inst in IF/ID
                    flush(1)   <= '1'; -- Bubble into ID/EX1
                    if draining then
                        state_next     <= S_HWINT_DRAIN;
                        drain_cnt_next <= drain_cnt; -- Pause drain
                    end if;

                -- 6. SWAP in ID (2-cycle split)
                elsif SWP = '1' then
                    if swp_active = '0' then
                        -- Cycle 1: Hold SWAP in IF/ID (safe even if mem_use = '1')
                        PC_Control      <= PC_HOLD;
                        stall(0)        <= '1';
                        swp_active_next <= '1';
                        if draining then
                            state_next     <= S_HWINT_DRAIN;
                            drain_cnt_next <= drain_cnt; -- Pause drain
                        end if;
                    else
                        -- Cycle 2: Release SWAP with swapped register ports
                        -- (SWP_HZ = swp_active = '1' this cycle)
                        swp_active_next <= '0';
                        if draining then
                            PC_Control <= PC_HOLD;
                            flush(0)   <= '1';
                            if drain_cnt = "00" then
                                state_next     <= S_HWINT_PUSH;
                                drain_cnt_next <= "11";
                            else
                                state_next     <= S_HWINT_DRAIN;
                                drain_cnt_next <= drain_cnt - 1;
                            end if;
                        elsif mem_use = '1' then
                            -- Corner case: mem_use during SWAP Cycle 2
                            PC_Control <= PC_HOLD;
                            flush(0)   <= '1';
                        else
                            PC_Control <= PC_NEXT;
                        end if;
                    end if;

                -- 7. Draining for HWINT (no EX2/ID stalls active)
                elsif draining then
                    PC_Control      <= PC_HOLD;
                    flush(0)        <= '1';
                    swp_active_next <= '0';
                    if drain_cnt = "00" then
                        state_next     <= S_HWINT_PUSH;
                        drain_cnt_next <= "11";
                    else
                        state_next     <= S_HWINT_DRAIN;
                        drain_cnt_next <= drain_cnt - 1;
                    end if;

                -- 8. Single-cycle MEM structural hazard (PUSH/POP/LDD/STD/CALL)
                elsif mem_use = '1' then
                    PC_Control      <= PC_HOLD;
                    flush(0)        <= '1';
                    swp_active_next <= '0';

                -- 9. Clean cycle
                --    Branch in ID predicted taken: the fetch stage is reading
                --    its immediate (the target) now, so PC <= read_data.
                --    (Always '0' in the static version.)
                elsif predict_taken = '1' then
                    PC_Control      <= PC_MEM;
                    predict_used    <= '1';
                    swp_active_next <= '0';
                else
                    PC_Control      <= PC_NEXT;
                    swp_active_next <= '0';
                end if;

        end case;
    end process;

end architecture;