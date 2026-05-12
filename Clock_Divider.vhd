----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 16.04.2026 15:16:54
-- Design Name: 
-- Module Name: Clock_Divider - Behavioral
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

entity clock_divider is
    Port (
        clk_100mhz : in  STD_LOGIC;
        rst        : in  STD_LOGIC;
        clk_1hz    : out STD_LOGIC;
        clk_2hz    : out STD_LOGIC
    );
end clock_divider;
 
architecture Behavioral of clock_divider is
 
    -- 100MHz / 2 = 50,000,000 counts per half period of 1Hz
    -- SIMULATION: change both to 5 for fast sim
    constant CNT_1HZ  : integer := 50000000;
    constant CNT_2HZ  : integer := 25000000;
 
    signal cnt_1hz_reg  : integer range 0 to CNT_1HZ  := 0;
    signal cnt_2hz_reg  : integer range 0 to CNT_2HZ  := 0;
    signal clk_1hz_reg  : STD_LOGIC := '0';
    signal clk_2hz_reg  : STD_LOGIC := '0';
 
begin
 
    -- 1Hz process
    process(clk_100mhz)
    begin
        if rising_edge(clk_100mhz) then
            if rst = '1' then
                cnt_1hz_reg <= 0;
                clk_1hz_reg <= '0';
            elsif cnt_1hz_reg = CNT_1HZ - 1 then
                cnt_1hz_reg <= 0;
                clk_1hz_reg <= not clk_1hz_reg;
            else
                cnt_1hz_reg <= cnt_1hz_reg + 1;
            end if;
        end if;
    end process;
 
    -- 2Hz process
    process(clk_100mhz)
    begin
        if rising_edge(clk_100mhz) then
            if rst = '1' then
                cnt_2hz_reg <= 0;
                clk_2hz_reg <= '0';
            elsif cnt_2hz_reg = CNT_2HZ - 1 then
                cnt_2hz_reg <= 0;
                clk_2hz_reg <= not clk_2hz_reg;
            else
                cnt_2hz_reg <= cnt_2hz_reg + 1;
            end if;
        end if;
    end process;
 
    clk_1hz <= clk_1hz_reg;
    clk_2hz <= clk_2hz_reg;
 
end Behavioral;


