-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The core, as the shell sees it: the loader, the controls and the board.
--
-- Until a whole game is there the board stays in reset and the picture is
-- black. The raster never stops, so the menu shows and HDMI keeps its signal
-- while a game loads.
--
-- keyb_col, nmi_press, settings and the upper joystick bits are the shell's
-- to give and not read here, so the tools warn about them.

library ieee;
use ieee.std_logic_1164.all;

use work.core_build_pkg.all;

entity core_top is
   port (
      clk            : in  std_logic_vector(CORE_CLOCKS - 1 downto 0);
      reset          : in  std_logic;

      ce_pix         : out std_logic;
      R              : out std_logic_vector(7 downto 0);
      G              : out std_logic_vector(7 downto 0);
      B              : out std_logic_vector(7 downto 0);
      HSync          : out std_logic;
      VSync          : out std_logic;
      HBlank         : out std_logic;
      VBlank         : out std_logic;

      AUDIO_L        : out std_logic_vector(15 downto 0);
      AUDIO_R        : out std_logic_vector(15 downto 0);
      AUDIO_S        : out std_logic;

      joystick_0     : in  std_logic_vector(31 downto 0);
      joystick_1     : in  std_logic_vector(31 downto 0);
      ps2_key        : in  std_logic_vector(10 downto 0);
      keyb_row       : out std_logic_vector(7 downto 0);
      keyb_col       : in  std_logic_vector(6 downto 0);
      nmi_press      : in  std_logic;
      settings       : in  std_logic_vector(4 downto 0);

      ioctl_download : in  std_logic;
      ioctl_index    : in  std_logic_vector(7 downto 0);
      ioctl_addr     : in  std_logic_vector(26 downto 0);
      ioctl_dout     : in  std_logic_vector(7 downto 0);
      ioctl_wr       : in  std_logic;
      ioctl_wait     : out std_logic;

      sram_ready     : in  std_logic;
      sram_req       : out std_logic;
      sram_we        : out std_logic;
      sram_addr      : out std_logic_vector(20 downto 0);
      sram_be        : out std_logic_vector(1 downto 0);
      sram_din       : out std_logic_vector(15 downto 0);
      sram_done      : in  std_logic;
      sram_dout      : in  std_logic_vector(15 downto 0)
   );
end entity;

architecture rtl of core_top is

   signal load_we     : std_logic;
   signal load_addr   : std_logic_vector(16 downto 0);
   signal load_data   : std_logic_vector(7 downto 0);
   signal test        : std_logic;
   signal ready       : std_logic;
   signal restart     : std_logic;

   signal pad_0       : std_logic_vector(6 downto 0);
   signal pad_1       : std_logic_vector(6 downto 0);
   signal coin        : std_logic;
   signal players     : std_logic_vector(7 downto 0);
   signal board_reset : std_logic := '1';
   signal audio       : std_logic_vector(15 downto 0);

begin

   loader : entity work.tetris_loader
   port map (
      i_clk          => clk(0),
      ioctl_download => ioctl_download,
      ioctl_index    => ioctl_index,
      ioctl_addr     => ioctl_addr,
      ioctl_dout     => ioctl_dout,
      ioctl_wr       => ioctl_wr,
      o_we           => load_we,
      o_addr         => load_addr,
      o_data         => load_data,
      o_test         => test,
      o_ready        => ready,
      o_restart      => restart
   );

   pad_0 <= joystick_0(7 downto 4) & joystick_0(2 downto 0);
   pad_1 <= joystick_1(7 downto 4) & joystick_1(2 downto 0);

   controls : entity work.tetris_controls
   port map (
      i_clk      => clk(0),
      i_pad_0    => pad_0,
      i_pad_1    => pad_1,
      ps2_key    => ps2_key,
      o_coin     => coin,
      o_players  => players
   );

   process (clk(0))
   begin
      if rising_edge(clk(0)) then
         board_reset <= reset or restart or not ready;
      end if;
   end process;

   board : entity work.tetris_board
   generic map (
      SAMPLE_CLOCKS => CORE_CLOCK_HZ(0) / AUDIO_SAMPLE_RATE
   )
   port map (
      i_clk       => clk(0),
      i_reset     => board_reset,
      i_show      => ready,
      i_test      => test,
      i_coin      => coin,
      i_players   => players,
      i_load_we   => load_we,
      i_load_addr => load_addr,
      i_load_data => load_data,
      o_load_busy => ioctl_wait,
      o_ce_pix    => ce_pix,
      o_r         => R,
      o_g         => G,
      o_b         => B,
      o_hsync     => HSync,
      o_vsync     => VSync,
      o_hblank    => HBlank,
      o_vblank    => VBlank,
      o_audio     => audio,
      sram_ready  => sram_ready,
      sram_req    => sram_req,
      sram_we     => sram_we,
      sram_addr   => sram_addr,
      sram_be     => sram_be,
      sram_din    => sram_din,
      sram_done   => sram_done,
      sram_dout   => sram_dout
   );

   AUDIO_L  <= audio;
   AUDIO_R  <= audio;
   AUDIO_S  <= '1';
   keyb_row <= (others => '1');

end architecture;
