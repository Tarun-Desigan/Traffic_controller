----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 16.04.2026 15:13:54
-- Design Name: 
-- Module Name: traffic_controller - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;


 
entity traffic_controller is
    Port (
        clk_100mhz  : in  STD_LOGIC;
        rst         : in  STD_LOGIC;
        ped_btn     : in  STD_LOGIC;
 
        -- Road outputs: bit2=Red bit1=Amber bit0=Green
        road_a      : out STD_LOGIC_VECTOR(2 downto 0);
        road_b      : out STD_LOGIC_VECTOR(2 downto 0);
        road_c      : out STD_LOGIC_VECTOR(2 downto 0);
 
        -- Pedestrian: bit1=Red man bit0=Green man
        ped_lights  : out STD_LOGIC_VECTOR(1 downto 0);
 
        -- Phase ID to PIC (Level 2)
        phase_id    : out STD_LOGIC_VECTOR(3 downto 0);
 
        -- Timer to PIC (Level 2)
        timer_out   : out STD_LOGIC_VECTOR(3 downto 0);
 
        -- Config write from PIC (Level 3)
        data_in     : in  STD_LOGIC_VECTOR(3 downto 0);
        reg_addr    : in  STD_LOGIC_VECTOR(1 downto 0);
        wr_en       : in  STD_LOGIC
    );
end traffic_controller;
 
architecture Behavioral of traffic_controller is
 
    -- --------------------------------------------------------
    -- UK traffic light states
    -- --------------------------------------------------------
    type state_type is (
        -- Road A
        S_A_GREEN,          -- Road A green
        S_A_AMBER,          -- Road A amber only (3s)
        S_A_REDAMBER,       -- Road A red+amber (2s) UK specific
        S_ALLRED_1,         -- All red safety gap after A (1s)
 
        -- Road B
        S_B_GREEN,
        S_B_AMBER,
        S_B_REDAMBER,
        S_ALLRED_2,
 
        -- Road C (minor road)
        S_C_GREEN,
        S_C_AMBER,
        S_C_REDAMBER,
        S_ALLRED_3,         -- Pedestrian check point 3
 
        -- Pedestrian crossing
        S_PED_WALK,         -- Green man solid (8s)
        S_PED_FLASH,        -- Green man flashing (4s) UK specific
        S_PED_CLEAR,        -- Red man clearance (3s)
        S_ALLRED_4          -- Final all-red before Road A
    );
 
    signal state : state_type := S_A_GREEN;
 
    -- --------------------------------------------------------
    -- Timing constants (fixed)
    -- --------------------------------------------------------
    constant T_AMBER        : integer := 3;   -- Amber duration (UK min 3s)
    constant T_REDAMBER     : integer := 2;   -- Red+Amber duration (UK 2s)
    constant T_ALLRED       : integer := 1;   -- All-red safety gap
    constant T_PED_FLASH    : integer := 4;   -- Flashing green man
    constant T_PED_CLEAR    : integer := 3;   -- Red man clearance
 
    -- --------------------------------------------------------
    -- Configurable timing registers (Level 3)
    -- --------------------------------------------------------
    signal green_major_time : integer range 5  to 30 := 10;
    signal green_minor_time : integer range 4  to 20 := 8;
    signal ped_walk_time    : integer range 5  to 15 := 8;
 
    -- --------------------------------------------------------
    -- Internal signals
    -- --------------------------------------------------------
    signal clk_1hz      : STD_LOGIC;
    signal clk_2hz      : STD_LOGIC;  -- For flashing green man
    signal timer        : integer range 0 to 31 := 0;
    signal ped_request  : STD_LOGIC := '0';
    signal btn_prev     : STD_LOGIC := '0';
    signal wr_en_prev   : STD_LOGIC := '0';
    signal flash_state  : STD_LOGIC := '0'; -- Toggles for flashing
 
    -- --------------------------------------------------------
    -- Component
    -- --------------------------------------------------------
    component clock_divider is
        Port (
            clk_100mhz : in  STD_LOGIC;
            rst        : in  STD_LOGIC;
            clk_1hz    : out STD_LOGIC;
            clk_2hz    : out STD_LOGIC
        );
    end component;
 
begin
 
    clk : clock_divider
        port map (
            clk_100mhz => clk_100mhz,
            rst        => rst,
            clk_1hz    => clk_1hz,
            clk_2hz    => clk_2hz
        );
 
    -- --------------------------------------------------------
    -- Flashing signal using 2Hz clock
    -- Used for flashing green man during S_PED_FLASH
    -- --------------------------------------------------------
    process(clk_2hz)
    begin
        if rising_edge(clk_2hz) then
            if rst = '1' then
                flash_state <= '0';
            else
                flash_state <= not flash_state;
            end if;
        end if;
    end process;
 
    -- --------------------------------------------------------
    -- Configuration register write (Level 3)
    -- --------------------------------------------------------
    process(clk_100mhz)
        variable new_val : integer range 0 to 31;
    begin
        if rising_edge(clk_100mhz) then
            if rst = '1' then
                green_major_time <= 10;
                green_minor_time <= 8;
                ped_walk_time    <= 8;
                wr_en_prev       <= '0';
            else
                wr_en_prev <= wr_en;
                if wr_en = '1' and wr_en_prev = '0' then
                    new_val := to_integer(unsigned(data_in));
                    case reg_addr is
                        when "00" =>
                            if new_val >= 5 and new_val <= 30 then
                                green_major_time <= new_val;
                            end if;
                        when "01" =>
                            if new_val >= 4 and new_val <= 20 then
                                green_minor_time <= new_val;
                            end if;
                        when "11" =>
                            if new_val >= 5 and new_val <= 15 then
                                ped_walk_time <= new_val;
                            end if;
                        when others => null;
                    end case;
                end if;
            end if;
        end if;
    end process;
 
    -- --------------------------------------------------------
    -- Pedestrian button edge detection and latch
    -- --------------------------------------------------------
    process(clk_100mhz)
    begin
        if rising_edge(clk_100mhz) then
            if rst = '1' then
                ped_request <= '0';
                btn_prev    <= '0';
            else
                btn_prev <= ped_btn;
                if ped_btn = '1' and btn_prev = '0' then
                    ped_request <= '1';
                end if;
                if state = S_PED_WALK then
                    ped_request <= '0';
                end if;
            end if;
        end if;
    end process;
 
    -- --------------------------------------------------------
    -- State machine and timer (1Hz)
    -- UK sequence: Green -> Amber -> Red+Amber -> Green
    -- Pedestrian check at every all-red gap
    -- --------------------------------------------------------
    process(clk_1hz)
    begin
        if rising_edge(clk_1hz) then
            if rst = '1' then
                state <= S_A_GREEN;
                timer <= green_major_time;
            else
                if timer = 0 then
                    case state is
 
                        -- ── Road A ──────────────────────────────────────
                        when S_A_GREEN =>
                            state <= S_A_AMBER;
                            timer <= T_AMBER;
 
                        when S_A_AMBER =>
                            state <= S_ALLRED_1;
                            timer <= T_ALLRED;
 
                        -- Ped check after Road A
                        when S_ALLRED_1 =>
                            if ped_request = '1' then
                                state <= S_PED_WALK;
                                timer <= ped_walk_time;
                            else
                                state <= S_B_REDAMBER;
                                timer <= T_REDAMBER;
                            end if;
 
                        -- ── Road B ──────────────────────────────────────
                        when S_B_REDAMBER =>
                            state <= S_B_GREEN;
                            timer <= green_major_time;
 
                        when S_B_GREEN =>
                            state <= S_B_AMBER;
                            timer <= T_AMBER;
 
                        when S_B_AMBER =>
                            state <= S_ALLRED_2;
                            timer <= T_ALLRED;
 
                        -- Ped check after Road B
                        when S_ALLRED_2 =>
                            if ped_request = '1' then
                                state <= S_PED_WALK;
                                timer <= ped_walk_time;
                            else
                                state <= S_C_REDAMBER;
                                timer <= T_REDAMBER;
                            end if;
 
                        -- ── Road C ──────────────────────────────────────
                        when S_C_REDAMBER =>
                            state <= S_C_GREEN;
                            timer <= green_minor_time;
 
                        when S_C_GREEN =>
                            state <= S_C_AMBER;
                            timer <= T_AMBER;
 
                        when S_C_AMBER =>
                            state <= S_ALLRED_3;
                            timer <= T_ALLRED;
 
                        -- Ped check after Road C
                        when S_ALLRED_3 =>
                            if ped_request = '1' then
                                state <= S_PED_WALK;
                                timer <= ped_walk_time;
                            else
                                state <= S_ALLRED_4;
                                timer <= T_ALLRED;
                            end if;
 
                        -- ── Pedestrian phase ────────────────────────────
                        when S_PED_WALK =>
                            state <= S_PED_FLASH;
                            timer <= T_PED_FLASH;
 
                        when S_PED_FLASH =>
                            state <= S_PED_CLEAR;
                            timer <= T_PED_CLEAR;
 
                        when S_PED_CLEAR =>
                            state <= S_ALLRED_4;
                            timer <= T_ALLRED;
 
                        -- ── Return to Road A ────────────────────────────
                        when S_ALLRED_4 =>
                            state <= S_A_REDAMBER;
                            timer <= T_REDAMBER;
 
                        when S_A_REDAMBER =>
                            state <= S_A_GREEN;
                            timer <= green_major_time;
 
                        when others =>
                            state <= S_A_GREEN;
                            timer <= green_major_time;
 
                    end case;
                else
                    timer <= timer - 1;
                end if;
            end if;
        end if;
    end process;
 
    -- --------------------------------------------------------
    -- Output logic
    -- Road encoding: "001"=Green "010"=Amber "100"=Red "110"=Red+Amber
    -- Ped encoding:  "01"=Green man "10"=Red man
    -- Safe defaults: all red
    -- --------------------------------------------------------
    process(state, flash_state)
    begin
        road_a     <= "100";
        road_b     <= "100";
        road_c     <= "100";
        ped_lights <= "10";
        phase_id   <= "0111";
 
        case state is
 
            -- Road A
            when S_A_GREEN =>
                road_a   <= "001"; phase_id <= "0001";
            when S_A_AMBER =>
                road_a   <= "010"; phase_id <= "0010";
            when S_A_REDAMBER =>
                road_a   <= "110"; phase_id <= "0010";
 
            -- Road B
            when S_B_GREEN =>
                road_b   <= "001"; phase_id <= "0011";
            when S_B_AMBER =>
                road_b   <= "010"; phase_id <= "0100";
            when S_B_REDAMBER =>
                road_b   <= "110"; phase_id <= "0100";
 
            -- Road C
            when S_C_GREEN =>
                road_c   <= "001"; phase_id <= "0101";
            when S_C_AMBER =>
                road_c   <= "010"; phase_id <= "0110";
            when S_C_REDAMBER =>
                road_c   <= "110"; phase_id <= "0110";
 
            -- All red gaps
            when S_ALLRED_1 | S_ALLRED_2 | S_ALLRED_3 | S_ALLRED_4 =>
                phase_id <= "0111";
 
            -- Pedestrian walk: solid green man
            when S_PED_WALK =>
                ped_lights <= "01"; phase_id <= "1000";
 
            -- Pedestrian flash: green man flashes using 2Hz clock
            when S_PED_FLASH =>
                if flash_state = '1' then
                    ped_lights <= "01";  -- green man on
                else
                    ped_lights <= "00";  -- both off (flash)
                end if;
                phase_id <= "1001";
 
            -- Pedestrian clear: red man
            when S_PED_CLEAR =>
                phase_id <= "1001";
 
            when others => null;
 
        end case;
    end process;
 
    -- Timer output to PIC
    timer_out <= std_logic_vector(to_unsigned(timer mod 16, 4));
 
end Behavioral;