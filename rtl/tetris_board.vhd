-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The Atari Tetris board: the 6502 at 1.79 MHz, its memory map, the interrupt,
-- the watchdog, and the video and sound parts.
--
--   0000 to 0FFF  RAM
--   1000 to 1FFF  playfield RAM
--   2000 to 23FF  palette, 256 bytes
--   2400 to 27FF  EEPROM, 512 bytes
--   2800 to 2BFF  the two POKEYs, 16 bytes each. Their inputs are the coins,
--                 the switches and the two players' controls.
--   3000          write: the watchdog
--   3400          write: lets one write to the EEPROM through
--   3800          write: ends the interrupt
--   3C00          write: coin counters, which this core does not have
--   4000 to 7FFF  program ROM, one of two banks of 16 KB, by the slapstic
--   8000 to FFFF  program ROM
--
-- The interrupt starts at lines 48, 112, 176 and 240, and ends 32 lines later
-- or when the program ends it. 180 pictures without a write to the watchdog,
-- 3 seconds, reset the board.
--
-- The EEPROM is in block RAM, erased when the core starts, and keeps what the
-- program writes until the core ends. A reset does not touch it.
--
-- The palette and the EEPROM share one block RAM: the palette at 000, the
-- EEPROM at 200 and 400 and up empty.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_board is
   generic (
      SAMPLE_CLOCKS : positive
   );
   port (
      i_clk       : in  std_logic;
      i_reset     : in  std_logic;
      i_show      : in  std_logic;

      -- 1 for what is on or pressed: the test switch, a coin, and the port
      -- with the players' controls
      i_test      : in  std_logic;
      i_coin      : in  std_logic;
      i_players   : in  std_logic_vector(7 downto 0);

      i_load_we   : in  std_logic;
      i_load_addr : in  std_logic_vector(16 downto 0);
      i_load_data : in  std_logic_vector(7 downto 0);
      o_load_busy : out std_logic;

      o_ce_pix    : out std_logic;
      o_r         : out std_logic_vector(7 downto 0);
      o_g         : out std_logic_vector(7 downto 0);
      o_b         : out std_logic_vector(7 downto 0);
      o_hsync     : out std_logic;
      o_vsync     : out std_logic;
      o_hblank    : out std_logic;
      o_vblank    : out std_logic;

      o_audio     : out std_logic_vector(15 downto 0);

      sram_ready  : in  std_logic;
      sram_req    : out std_logic;
      sram_we     : out std_logic;
      sram_addr   : out std_logic_vector(20 downto 0);
      sram_be     : out std_logic_vector(1 downto 0);
      sram_din    : out std_logic_vector(15 downto 0);
      sram_done   : in  std_logic;
      sram_dout   : in  std_logic_vector(15 downto 0)
   );
end entity;

architecture rtl of tetris_board is

   signal watchdog   : unsigned(7 downto 0) := (others => '0');
   signal bite       : std_logic := '0';
   signal reset      : std_logic := '1';
   signal reset_n    : std_logic := '0';

   signal ce_pix     : std_logic;
   signal ce_cpu     : std_logic;
   signal ce_d       : std_logic_vector(1 downto 0) := "00";
   signal line_start : std_logic;
   signal line       : unsigned(8 downto 0);
   signal col        : unsigned(5 downto 0);
   signal sub        : unsigned(2 downto 0);
   signal last       : std_logic;
   signal row        : unsigned(7 downto 0);
   signal hsync      : std_logic;
   signal vsync      : std_logic;
   signal hblank     : std_logic;
   signal vblank     : std_logic;

   -- the CPU's bus
   signal cpu_a      : std_logic_vector(23 downto 0);
   signal cpu_do     : std_logic_vector(7 downto 0);
   signal cpu_rw_n   : std_logic;
   signal a          : std_logic_vector(15 downto 0) := (others => '0');
   signal do         : std_logic_vector(7 downto 0) := (others => '0');
   signal di         : std_logic_vector(7 downto 0) := (others => '0');
   signal rw_n       : std_logic := '1';
   signal irq_n      : std_logic := '1';

   signal wr         : std_logic;
   signal ram_we     : std_logic;
   signal map_we     : std_logic;
   signal small_we   : std_logic;
   signal pokey1_we  : std_logic;
   signal pokey2_we  : std_logic;
   signal unlocked   : std_logic := '0';

   signal bank       : std_logic;
   signal prog_req   : std_logic;
   signal prog_addr  : std_logic_vector(15 downto 0);
   signal prog_q     : std_logic_vector(7 downto 0);
   signal ram_q      : std_logic_vector(7 downto 0);
   signal map_q      : std_logic_vector(7 downto 0);
   signal small_addr : std_logic_vector(10 downto 0);
   signal small_q    : std_logic_vector(7 downto 0);
   signal pokey1_q   : std_logic_vector(7 downto 0);
   signal pokey2_q   : std_logic_vector(7 downto 0);
   signal in0        : std_logic_vector(7 downto 0);

   signal scan_addr  : std_logic_vector(11 downto 0);
   signal scan_q     : std_logic_vector(7 downto 0);
   signal pal_addr   : std_logic_vector(7 downto 0);
   signal pal_at     : std_logic_vector(10 downto 0);
   signal pal_q      : std_logic_vector(7 downto 0);
   signal tile_req   : std_logic;
   signal tile_addr  : std_logic_vector(14 downto 0);
   signal tile_done  : std_logic;
   signal tile_data  : std_logic_vector(15 downto 0);

   signal level1     : unsigned(5 downto 0);
   signal level2     : unsigned(5 downto 0);
   signal level      : unsigned(6 downto 0) := (others => '0');

begin

   ------------------------------------------------------------------
   -- reset, watchdog and interrupt
   ------------------------------------------------------------------

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         bite <= '0';
         if i_reset = '1' then
            watchdog <= (others => '0');
         elsif wr = '1' and a(15 downto 10) = "001100" then
            watchdog <= (others => '0');
         elsif line_start = '1' and line = 240 then
            if watchdog = 179 then
               watchdog <= (others => '0');
               bite     <= '1';
            else
               watchdog <= watchdog + 1;
            end if;
         end if;
         reset   <= i_reset or bite;
         reset_n <= not (i_reset or bite);
      end if;
   end process;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if reset = '1' then
            irq_n <= '1';
         elsif wr = '1' and a(15 downto 10) = "001110" then
            irq_n <= '1';
         elsif line_start = '1' and line(8) = '0' and line(3 downto 0) = 0 and line(4) = '1' then
            irq_n <= not line(5);
         end if;
      end if;
   end process;

   ------------------------------------------------------------------
   -- CPU
   ------------------------------------------------------------------

   cpu : entity work.T65
   port map (
      Mode    => "00",
      BCD_en  => '1',
      Res_n   => reset_n,
      Enable  => ce_cpu,
      Clk     => i_clk,
      Rdy     => '1',
      Abort_n => '1',
      IRQ_n   => irq_n,
      NMI_n   => '1',
      SO_n    => '1',
      R_W_n   => cpu_rw_n,
      Sync    => open,
      EF      => open,
      MF      => open,
      XF      => open,
      ML_n    => open,
      VP_n    => open,
      VDA     => open,
      VPA     => open,
      A       => cpu_a,
      DI      => di,
      DO      => cpu_do,
      Regs    => open,
      DEBUG   => open,
      NMI_ack => open
   );

   -- The T65 has an asynchronous reset, which must not reach the block RAMs, so
   -- its bus goes through registers without one.
   process (i_clk)
   begin
      if rising_edge(i_clk) then
         a    <= cpu_a(15 downto 0);
         do   <= cpu_do;
         rw_n <= cpu_rw_n;
         ce_d <= ce_d(0) & ce_cpu;
      end if;
   end process;

   -- a write is at the end of its cycle
   wr        <= ce_cpu and not rw_n and not reset;
   ram_we    <= wr when a(15 downto 12) = x"0" else '0';
   map_we    <= wr when a(15 downto 12) = x"1" else '0';
   small_we  <= wr and (not a(10) or unlocked) when a(15 downto 11) = "00100" else '0';
   pokey1_we <= wr when a(15 downto 10) = "001010" and a(4) = '0' else '0';
   pokey2_we <= wr when a(15 downto 10) = "001010" and a(4) = '1' else '0';

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if reset = '1' then
            unlocked <= '0';
         elsif wr = '1' and a(15 downto 10) = "001101" then
            unlocked <= '1';
         elsif wr = '1' and a(15 downto 10) = "001001" then
            unlocked <= '0';
         end if;
      end if;
   end process;

   -- what the CPU reads. The slowest is the ROM, which has its answer half way
   -- through the CPU's 31 or 32 clocks.
   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if rw_n = '0' then
            di <= do;
         elsif a(15) = '1' or a(14) = '1' then
            di <= prog_q;
         else
            case a(13 downto 12) is
               when "00" =>
                  di <= ram_q;
               when "01" =>
                  di <= map_q;
               when "10" =>
                  if a(11) = '0' then
                     di <= small_q;
                  elsif a(4) = '0' then
                     di <= pokey1_q;
                  else
                     di <= pokey2_q;
                  end if;
               when others =>
                  di <= x"FF";
            end case;
         end if;
      end if;
   end process;

   ------------------------------------------------------------------
   -- memories
   ------------------------------------------------------------------

   slapstic : entity work.tetris_slapstic
   port map (
      i_clk   => i_clk,
      i_reset => reset,
      i_ce    => ce_cpu,
      i_addr  => a,
      o_bank  => bank
   );

   prog_req  <= ce_d(1) and rw_n and (a(15) or a(14)) and not reset;
   prog_addr <= a when a(15) = '1' else '0' & bank & a(13 downto 0);

   memory : entity work.tetris_memory
   port map (
      i_clk       => i_clk,
      i_tile_req  => tile_req,
      i_tile_addr => tile_addr,
      o_tile_done => tile_done,
      i_prog_req  => prog_req,
      i_prog_addr => prog_addr,
      o_prog_data => prog_q,
      i_load_we   => i_load_we,
      i_load_addr => i_load_addr,
      i_load_data => i_load_data,
      o_load_busy => o_load_busy,
      o_data      => tile_data,
      sram_ready  => sram_ready,
      sram_req    => sram_req,
      sram_we     => sram_we,
      sram_addr   => sram_addr,
      sram_be     => sram_be,
      sram_din    => sram_din,
      sram_done   => sram_done,
      sram_dout   => sram_dout
   );

   ram : entity work.tetris_ram
   generic map (ADDR_BITS => 12, ONES_FROM => 4096)
   port map (
      i_clk    => i_clk,
      i_we     => ram_we,
      i_addr_a => a(11 downto 0),
      i_data_a => do,
      o_data_a => ram_q,
      i_addr_b => (others => '0'),
      o_data_b => open
   );

   playfield : entity work.tetris_ram
   generic map (ADDR_BITS => 12, ONES_FROM => 4096)
   port map (
      i_clk    => i_clk,
      i_we     => map_we,
      i_addr_a => a(11 downto 0),
      i_data_a => do,
      o_data_a => map_q,
      i_addr_b => scan_addr,
      o_data_b => scan_q
   );

   small_addr <= "010" & a(7 downto 0) when a(10) = '1' and a(8) = '0' else
                 "011" & a(7 downto 0) when a(10) = '1' else
                 "000" & a(7 downto 0);
   pal_at     <= "000" & pal_addr;

   palette_and_eeprom : entity work.tetris_ram
   generic map (ADDR_BITS => 11, ONES_FROM => 512)
   port map (
      i_clk    => i_clk,
      i_we     => small_we,
      i_addr_a => small_addr,
      i_data_a => do,
      o_data_a => small_q,
      i_addr_b => pal_at,
      o_data_b => pal_q
   );

   ------------------------------------------------------------------
   -- video
   ------------------------------------------------------------------

   raster : entity work.tetris_raster
   port map (
      i_clk        => i_clk,
      o_ce_pix     => ce_pix,
      o_ce_cpu     => ce_cpu,
      o_line_start => line_start,
      o_line       => line,
      o_col        => col,
      o_sub        => sub,
      o_last       => last,
      o_row        => row,
      o_hsync      => hsync,
      o_vsync      => vsync,
      o_hblank     => hblank,
      o_vblank     => vblank
   );

   o_ce_pix <= ce_pix;

   video : entity work.tetris_video
   port map (
      i_clk       => i_clk,
      i_ce_pix    => ce_pix,
      i_show      => i_show,
      i_col       => col,
      i_sub       => sub,
      i_last      => last,
      i_row       => row,
      i_hsync     => hsync,
      i_vsync     => vsync,
      i_hblank    => hblank,
      i_vblank    => vblank,
      o_map_addr  => scan_addr,
      i_map_data  => scan_q,
      o_pal_addr  => pal_addr,
      i_pal_data  => pal_q,
      o_tile_req  => tile_req,
      o_tile_addr => tile_addr,
      i_tile_done => tile_done,
      i_tile_data => tile_data,
      o_r         => o_r,
      o_g         => o_g,
      o_b         => o_b,
      o_hsync     => o_hsync,
      o_vsync     => o_vsync,
      o_hblank    => o_hblank,
      o_vblank    => o_vblank
   );

   ------------------------------------------------------------------
   -- sound and inputs
   ------------------------------------------------------------------

   -- The first port: test switch, 0 below and above the picture, two spare
   -- switches, the switches that stop the picture for a repair (freeze step
   -- and freeze, both off), and the two coin slots, of which this core has one.
   in0 <= i_test & not vblank & "0000" & i_coin & '0';

   pokey1 : entity work.tetris_pokey
   port map (
      i_clk    => i_clk,
      i_reset  => reset,
      i_ce     => ce_cpu,
      i_we     => pokey1_we,
      i_addr   => a(3 downto 0),
      i_data   => do,
      o_data   => pokey1_q,
      i_inputs => in0,
      o_level  => level1
   );

   pokey2 : entity work.tetris_pokey
   port map (
      i_clk    => i_clk,
      i_reset  => reset,
      i_ce     => ce_cpu,
      i_we     => pokey2_we,
      i_addr   => a(3 downto 0),
      i_data   => do,
      o_data   => pokey2_q,
      i_inputs => i_players,
      o_level  => level2
   );

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         level <= resize(level1, 7) + resize(level2, 7);
      end if;
   end process;

   sound : entity work.tetris_sound
   generic map (SAMPLE_CLOCKS => SAMPLE_CLOCKS)
   port map (
      i_clk   => i_clk,
      i_level => level,
      o_audio => o_audio
   );

end architecture;
