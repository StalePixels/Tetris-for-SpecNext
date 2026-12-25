-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- Atari's POKEY, the parts that this board uses: the four sound channels with
-- all of their modes, the random number and the 8 inputs, which the board uses
-- as an input port. There is no keyboard, serial port, paddle timing, two-tone
-- mode or interrupt here: the board connects none of them.
--
--   write  0, 2, 4, 6   AUDF1 to 4: a channel's divider
--          1, 3, 5, 7   AUDC1 to 4: bit 7 off = only when poly 5 is 1;
--                       bit 5 a square wave, else bit 6 poly 4, else poly 17;
--                       bit 4 the volume alone, bits 3 to 0 the volume
--          8            AUDCTL: 7 poly 9 for poly 17; 6 and 5 channels 1 and 3
--                       at the full rate; 4 and 3 join 1 with 2, and 3 with 4;
--                       2 and 1 high-pass 1 with 3, and 2 with 4; 0 the slow
--                       rate is 1/114, not 1/28
--          9            STIMER: starts the four channels again
--          F            SKCTL: with bits 1 and 0 at 0 the counters stand still
--   read   8            ALLPOT, the inputs
--          A            RANDOM
--
-- A clock of the chip is i_ce, and its work is spread over the i_clk after it,
-- one channel each. A channel counts up from its divider's complement. When it
-- passes FF it starts again, a fixed number of clocks later, and its output
-- takes its next value. That number is 1 at the slow rates, 4 at the full rate
-- and 7 for two channels joined at the full rate. In a pair, the upper channel
-- counts the lower one's turns.
--
-- The facts are from MAME's pokey device, by Brad Oliver, Eric Smith, Juergen
-- Buchmueller and others.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_pokey is
   port (
      i_clk    : in  std_logic;
      i_reset  : in  std_logic;
      i_ce     : in  std_logic;                      -- 11 clocks apart or more

      i_we     : in  std_logic;                      -- one clock, with i_ce
      i_addr   : in  std_logic_vector(3 downto 0);
      i_data   : in  std_logic_vector(7 downto 0);
      o_data   : out std_logic_vector(7 downto 0);
      i_inputs : in  std_logic_vector(7 downto 0);

      o_level  : out unsigned(5 downto 0) := (others => '0')   -- 0 to 60
   );
end entity;

architecture rtl of tetris_pokey is

   type bytes_t   is array (0 to 3) of std_logic_vector(7 downto 0);
   type counts_t  is array (0 to 3) of unsigned(7 downto 0);
   type borrows_t is array (0 to 1) of unsigned(2 downto 0);

   -- the order in which the chip's channels go
   type order_t is array (0 to 3) of natural range 0 to 3;
   constant ORDER : order_t := (2, 3, 0, 1);

   signal audf     : bytes_t := (others => (others => '0'));
   signal audc     : bytes_t := (others => (others => '0'));
   signal audctl   : std_logic_vector(7 downto 0) := (others => '0');
   signal run      : std_logic := '0';

   signal poly4    : std_logic_vector(3 downto 0) := x"1";
   signal poly5    : std_logic_vector(4 downto 0) := "00001";
   signal poly9    : std_logic_vector(8 downto 0) := '0' & x"FF";
   signal poly17   : std_logic_vector(16 downto 0) := '1' & x"FF7F";
   signal div28    : unsigned(4 downto 0) := (others => '0');
   signal div114   : unsigned(6 downto 0) := (others => '0');
   signal tick28   : std_logic := '0';
   signal tick114  : std_logic := '0';
   signal slow     : std_logic;
   signal counting : std_logic := '0';                -- run, as of this clock

   signal count    : counts_t := (others => (others => '0'));
   -- clocks until a turn that is due: channels 1 and 3, and for channels 2
   -- and 4, which always turn in the same clock, one bit
   signal borrow   : borrows_t := (others => (others => '0'));
   signal borrow_u : std_logic_vector(0 to 1) := "00";
   signal wave     : std_logic_vector(3 downto 0) := "0000";
   signal held     : std_logic_vector(1 downto 0) := "00";

   signal step     : unsigned(3 downto 0) := x"0";
   signal sum      : unsigned(5 downto 0) := (others => '0');

begin

   process (i_addr, i_inputs, run, audctl, poly9, poly17)
   begin
      case i_addr is
         when x"8" =>
            o_data <= i_inputs and (i_inputs'range => run);
         when x"A" =>
            if audctl(7) = '1' then
               o_data <= poly9(7 downto 0);
            else
               o_data <= poly17(15 downto 8);
            end if;
         when others =>
            o_data <= x"FF";
      end case;
   end process;

   ------------------------------------------------------------------
   -- the shift registers and the slow clocks
   ------------------------------------------------------------------

   slow <= tick114 when audctl(0) = '1' else tick28;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if run = '0' then
            poly4    <= x"1";
            poly5    <= "00001";
            poly9    <= '0' & x"FF";
            poly17   <= '1' & x"FF7F";
            div28    <= (others => '0');
            div114   <= (others => '0');
            tick28   <= '0';
            tick114  <= '0';
            counting <= '0';
         elsif i_ce = '1' then
            counting <= '1';
            poly4  <= poly4(2 downto 0) & not (poly4(2) xor poly4(3));
            poly5  <= poly5(3 downto 0) & not (poly5(2) xor poly5(4));
            poly9  <= (poly9(0) xor poly9(5)) & poly9(8 downto 1);
            poly17 <= poly17(0) & poly17(16 downto 9) & (poly17(8) xor poly17(13)) &
                      poly17(7 downto 1);

            tick28  <= '0';
            tick114 <= '0';
            if div28 = 27 then
               div28  <= (others => '0');
               tick28 <= '1';
            else
               div28 <= div28 + 1;
            end if;
            if div114 = 113 then
               div114  <= (others => '0');
               tick114 <= '1';
            else
               div114 <= div114 + 1;
            end if;
         end if;
      end if;
   end process;

   ------------------------------------------------------------------
   -- the channels: step 1 counts, steps 2 to 5 end the channels that are
   -- due, steps 6 to 9 add up the volumes
   ------------------------------------------------------------------

   process (i_clk)
      variable c       : natural range 0 to 3;
      variable joined  : std_logic;
      variable turn    : std_logic;
      variable level   : std_logic;
      variable restart : std_logic_vector(3 downto 0);
      variable up      : std_logic_vector(3 downto 0);
      variable due     : borrows_t;
      variable p       : natural range 0 to 1;        -- the pair of c
   begin
      if rising_edge(i_clk) then
         restart := "0000";
         up      := "0000";
         due     := ("001", "001");

         if i_ce = '1' then
            step <= x"1";
         elsif step = 9 then
            step <= x"0";
         elsif step /= 0 then
            step <= step + 1;
         end if;

         if step = 1 and counting = '1' then
            for i in 0 to 1 loop
               -- channels 1 and 3, then 2 and 4
               joined := audctl(4 - i);
               if audctl(6 - i) = '1' then
                  up(2 * i) := '1';
                  if joined = '1' then
                     due(i) := "111";
                  else
                     due(i) := "100";
                  end if;
               else
                  up(2 * i) := slow;
               end if;
               up(2 * i + 1) := slow and not joined;
            end loop;
         end if;

         if step >= 2 and step <= 5 then
            c := ORDER(to_integer(step(1 downto 0) + "10"));
            if c >= 2 then
               p := 1;
            else
               p := 0;
            end if;
            joined := audctl(4 - p);
            turn   := '0';
            if c = 1 or c = 3 then
               turn        := borrow_u(p);
               borrow_u(p) <= '0';
            elsif borrow(p) /= 0 then
               borrow(p) <= borrow(p) - 1;
               if borrow(p) = 1 then
                  turn := '1';
               end if;
            end if;
            if turn = '1' then
               if c = 0 or c = 2 then
                  if joined = '1' then
                     up(c + 1) := '1';
                  else
                     restart(c) := '1';
                  end if;
               else
                  restart(c)     := '1';
                  restart(c - 1) := joined;
               end if;

               if audc(c)(7) = '1' or poly5(0) = '1' then
                  if audc(c)(5) = '1' then
                     wave(c) <= not wave(c);
                  elsif audc(c)(6) = '1' then
                     wave(c) <= poly4(0);
                  elsif audctl(7) = '1' then
                     wave(c) <= poly9(0);
                  else
                     wave(c) <= poly17(0);
                  end if;
               end if;

               -- a turn of channel 3 holds channel 1's output for its high
               -- pass, and one of channel 4 channel 2's
               if c = 2 then
                  held(0) <= wave(0) or not audctl(2);
               elsif c = 3 then
                  held(1) <= wave(1) or not audctl(1);
               end if;
            end if;
         end if;

         if step = 6 then
            sum <= (others => '0');
         end if;
         for i in 0 to 3 loop
            level := wave(i);
            if i < 2 then
               level := wave(i) xor held(i);
            end if;
            if step = 6 + i and (level = '1' or audc(i)(4) = '1') then
               if i = 0 then
                  sum <= "00" & unsigned(audc(i)(3 downto 0));
               else
                  sum <= sum + unsigned(audc(i)(3 downto 0));
               end if;
            end if;
         end loop;
         if step = 0 then
            o_level <= sum;
         end if;

         if i_we = '1' then
            case i_addr is
               when x"0" | x"2" | x"4" | x"6" =>
                  audf(to_integer(unsigned(i_addr(2 downto 1)))) <= i_data;
               when x"1" | x"3" | x"5" | x"7" =>
                  audc(to_integer(unsigned(i_addr(2 downto 1)))) <= i_data;
               when x"8" =>
                  audctl <= i_data;
               when x"9" =>
                  restart := "1111";
                  wave    <= "0000";
                  held    <= "11";
               when x"F" =>
                  run <= i_data(1) or i_data(0);
               when others =>
                  null;
            end case;
         end if;

         for i in 0 to 3 loop
            if restart(i) = '1' then
               count(i) <= not unsigned(audf(i));
            elsif up(i) = '1' then
               count(i) <= count(i) + 1;
            end if;
         end loop;
         for i in 0 to 1 loop
            if restart(2 * i) = '1' then
               borrow(i) <= (others => '0');
            elsif up(2 * i) = '1' and count(2 * i) = x"FF" and borrow(i) = 0 then
               borrow(i) <= due(i);
            end if;
            if restart(2 * i + 1) = '1' then
               borrow_u(i) <= '0';
            elsif up(2 * i + 1) = '1' and count(2 * i + 1) = x"FF" then
               borrow_u(i) <= '1';
            end if;
         end loop;

         if i_reset = '1' then
            audc   <= (others => (others => '0'));
            audctl <= (others => '0');
            run    <= '0';
         end if;
      end if;
   end process;

end architecture;
