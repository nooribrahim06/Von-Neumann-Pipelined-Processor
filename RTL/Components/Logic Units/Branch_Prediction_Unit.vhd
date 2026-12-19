library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Branch predictor: one 2-bit dynamic predictor with the target taken in fetch.
--
-- ENABLE = false  (static version, the one that is ranked)
--   Static "not taken": predict_taken = '0', and the EX2 redirect is exactly
--   the old jmp_result with the immediate as target. Nothing else is left,
--   so synthesis removes every piece of the predictor.
--
-- ENABLE = true   (dynamic version)
--   * One 2-bit predictor (a single FSM shared by all JZ / JN / JC), reset to
--     01 = weak predict not taken. Prediction = state(1).
--
--        state                    Taken   Not taken
--        11 strong predict taken   11       10
--        10 weak   predict taken   11       00
--        01 weak   predict not     11       00
--        00 strong predict not     01       00
--
--   * Prediction, branch in ID. Its target is the immediate word that the
--     fetch stage is reading this very cycle (read_data), so on a "taken"
--     prediction the hazard unit loads PC <= read_data (PC MUX "11") and the
--     target is fetched next cycle: the address is calculated in fetch.
--       JZ / JN / JC : taken if state(1) = 1
--       JMP / CALL   : always taken (unconditional, FSM not used)
--   * Check, branch in EX2 (where the flags decide it, as before):
--       redirect = actual taken XOR predicted taken
--       target   = immediate   if actually taken   (predicted not taken)
--                  PC + 1      if not taken         (predicted taken)
--     (PC of a 2-word instruction is the address of its immediate word, so
--     PC + 1 is the instruction after the branch.)
--   * Update, branch in EX2: every JZ / JN / JC moves the FSM with its actual
--     outcome.
entity branch_predictor is
    generic (
        ENABLE : boolean := false
    );
    port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        -- ID: branch in IF/ID (control unit outputs)
        id_jtype        : in  std_logic_vector(1 downto 0);
        id_jmp_call     : in  std_logic;
        predict_taken   : out std_logic;   -- to the hazard unit
        -- EX2: branch being resolved (EX1/EX2 register)
        ex2_jtype       : in  std_logic_vector(1 downto 0);
        ex2_pc          : in  std_logic_vector(11 downto 0);
        ex2_imm         : in  std_logic_vector(11 downto 0);
        ex2_pred        : in  std_logic;   -- it was predicted taken in ID
        ex2_taken       : in  std_logic;   -- actual outcome (jmp_result)
        redirect        : out std_logic;   -- to the hazard unit (PC_IMM + flush)
        redirect_target : out std_logic_vector(11 downto 0)  -- to the PC MUX
    );
end entity branch_predictor;

architecture rtl of branch_predictor is
begin

    static_g : if not ENABLE generate
        predict_taken   <= '0';
        redirect        <= ex2_taken;
        redirect_target <= ex2_imm;
    end generate;

    dynamic_g : if ENABLE generate
        constant STRONG_NT : std_logic_vector(1 downto 0) := "00";
        constant WEAK_NT   : std_logic_vector(1 downto 0) := "01";
        constant WEAK_T    : std_logic_vector(1 downto 0) := "10";
        constant STRONG_T  : std_logic_vector(1 downto 0) := "11";
        signal state, state_next : std_logic_vector(1 downto 0);
        signal pc_plus1          : std_logic_vector(11 downto 0);
    begin
        predict_taken <= '1' when id_jmp_call = '1' or
                                  (id_jtype /= "00" and state(1) = '1')
                         else '0';

        redirect        <= ex2_taken xor ex2_pred;
        pc_plus1        <= std_logic_vector(unsigned(ex2_pc) + 1);
        redirect_target <= ex2_imm when ex2_taken = '1' else pc_plus1;

        -- next state (the FSM above)
        process(state, ex2_taken)
        begin
            case state is
                when STRONG_T =>
                    if ex2_taken = '1' then state_next <= STRONG_T; else state_next <= WEAK_T;    end if;
                when WEAK_T =>
                    if ex2_taken = '1' then state_next <= STRONG_T; else state_next <= STRONG_NT; end if;
                when WEAK_NT =>
                    if ex2_taken = '1' then state_next <= STRONG_T; else state_next <= STRONG_NT; end if;
                when others =>  -- STRONG_NT
                    if ex2_taken = '1' then state_next <= WEAK_NT;  else state_next <= STRONG_NT; end if;
            end case;
        end process;

        process(clk, rst)
        begin
            if rst = '1' then
                state <= WEAK_NT;
            elsif rising_edge(clk) then
                if ex2_jtype /= "00" then        -- a JZ / JN / JC is resolved
                    state <= state_next;
                end if;
            end if;
        end process;
    end generate;

end architecture rtl;
