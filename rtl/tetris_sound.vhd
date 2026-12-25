-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The level of both POKEYs as audio samples.
--
-- A sample is the sum of the level over the whole of its time, so the edges
-- between two samples count for the part of the time that they had. A filter
-- at 8 Hz then takes the steady part out, as the capacitor in front of the
-- board's amplifier does.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_sound is
   generic (
      SAMPLE_CLOCKS : positive range 512 to 2048
   );
   port (
      i_clk   : in  std_logic;
      i_level : in  unsigned(6 downto 0);     -- 0 to 120
      o_audio : out std_logic_vector(15 downto 0) := (others => '0')
   );
end entity;

architecture rtl of tetris_sound is

   constant SLOW : natural := 10;             -- 2 ** SLOW samples

   signal tick   : natural range 0 to SAMPLE_CLOCKS - 1 := 0;
   signal total  : unsigned(17 downto 0) := (others => '0');
   signal sample : unsigned(15 downto 0) := (others => '0');
   signal steady : signed(16 + SLOW downto 0) := (others => '0');
   signal moving : signed(16 downto 0) := (others => '0');
   signal stage  : std_logic_vector(1 downto 0) := "00";

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         stage <= stage(0) & '0';

         if tick = SAMPLE_CLOCKS - 1 then
            tick     <= 0;
            total    <= resize(i_level, total'length);
            sample   <= total(17 downto 2);
            stage(0) <= '1';
         else
            tick  <= tick + 1;
            total <= total + i_level;
         end if;

         if stage(0) = '1' then
            moving <= signed('0' & sample) - steady(16 + SLOW downto SLOW);
         end if;

         if stage(1) = '1' then
            steady <= steady + moving;
            if moving > 32767 then
               o_audio <= x"7FFF";
            elsif moving < -32768 then
               o_audio <= x"8000";
            else
               o_audio <= std_logic_vector(moving(15 downto 0));
            end if;
         end if;
      end if;
   end process;

end architecture;
