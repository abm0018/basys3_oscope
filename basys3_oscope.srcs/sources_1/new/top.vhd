----------------------------------------------------------------------------------
-- Engineer: Alex Mitchell
-- Create Date: 01/24/2026 01:10:44 PM
-- Module Name: top - Behavioral
-- Project Name: Experimental "Oscope" w/basys3
-- Target Devices: BASYS3
-- Tool Versions: Vivado 2025.1+
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use IEEE.MATH_REAL.ALL; --needed for ceil(log2(real())))

entity top is
    generic(
        SIMULATION_ENABLE : boolean := false
    );
    port(
        vauxp6 : in std_logic;
        vauxn6 : in std_logic;
        CLK100MHZ : in std_logic;
        --sw : in std_logic_vector(15 downto 0);
        --LED : out std_logic_vector(15 downto 0);
        --seg : out std_logic_vector(6 downto 0);
        --btnC : in std_logic;
        --btnU : in std_logic;
        --btnL : in std_logic;
        --btnR : in std_logic;
        --btnD : in std_logic;
        --JA : inout std_logic_vector(7 downto 0);
        --JB : inout std_logic_vector(7 downto 0);
        --JC : inout std_logic_vector(7 downto 0);
        vgaRed : out std_logic_vector(3 downto 0);
        vgaBlue : out std_logic_vector(3 downto 0);
        vgaGreen : out std_logic_vector(3 downto 0);
        Hsync : out std_logic;
        Vsync : out std_logic
        --RsRx : in std_logic;
        --RxTx : out std_logic;
        --PS2Clk : in std_logic;
        --PS2Data : in std_logic
    );
end top;

architecture Behavioral of top is

constant XRES : natural := 640;                                 --VGA display width, Also used for ram depth
constant YRES : natural := 480;                                 --VGA display height

-- DWIDTH - I may not want ceil, I used floor to keep the result on the display, if I used ceil, I think the result could be too high
constant DWIDTH : natural := natural(floor(log2(real(YRES))));   --number of bits in RAM, going to scale result to fit in vertical range of display
constant TEXT_START : natural := 2**DWIDTH;                      -- Here is the end of the display area used for analog plotting, after here, we plot text if desired

COMPONENT xadc_wiz_0
  PORT (
    m_axis_tvalid : OUT STD_LOGIC;
    m_axis_tready : IN STD_LOGIC;
    m_axis_tdata : OUT STD_LOGIC_VECTOR(15 DOWNTO 0);
    m_axis_tid : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
    m_axis_aclk : IN STD_LOGIC;
    s_axis_aclk : IN STD_LOGIC;
    m_axis_resetn : IN STD_LOGIC;
    vp_in : IN STD_LOGIC;
    vn_in : IN STD_LOGIC;
    vauxp6 : IN STD_LOGIC;
    vauxn6 : IN STD_LOGIC;
    channel_out : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
    eoc_out : OUT STD_LOGIC;
    alarm_out : OUT STD_LOGIC;
    eos_out : OUT STD_LOGIC;
    busy_out : OUT STD_LOGIC 
  );
END COMPONENT;

component SDPRAM is
    Generic(
        g_DWIDTH : natural := DWIDTH; --Bits
        g_DEPTH : natural := 1024; --Words
        g_INPUTREGS : natural := 2; --Number of registers on input, min = 1
        g_OUTPUTREGS : natural := 2; --Number of registers on output, required for URAM
        g_RAMSTYLE : string := "BLOCK" --Options: block, distributed, registers, ultra, mixed, auto
    );
    Port(
        clka : in std_logic; --write port clock. If using URAM, this is the only clock used
        ena : in std_logic;
        wea : in std_logic;
        addra : in std_logic_vector( natural(ceil(log2(real(g_DEPTH))))-1 downto 0);
        dina : in std_logic_vector(g_DWIDTH-1 downto 0);
        
        clkb : in std_logic; --read port clock        
        enb : in std_logic;
        addrb : in std_logic_vector( natural(ceil(log2(real(g_DEPTH))))-1 downto 0);
        doutb : out std_logic_vector(g_DWIDTH-1 downto 0)
    );
end component;

component VGASyncs is
    Generic (
        g_DEBUGENABLE : string := "FALSE";
        g_VRES : natural := 480; --Lines
        g_HRES : natural := 640; --Pixels per line
        g_HBACK_CC : natural := 128; --Clocks for Horizontal back porch
        g_HFRONT_CC : natural := 24; --Clocks for Vertical front porch
        g_HSYNC_CC : natural := 40; --Clocks to hold HSYNC LOW
        g_VFRONT_ROWS : natural := 9; --was 10
        g_VSYNC_ROWS : natural := 3;
        g_VBACK_ROWS : natural := 28 --was 33
    );
    Port (
        i_clock : in std_logic; -- Must be pixel clock for display
        o_hsync : out std_logic; -- sync signal to vga display
        o_vsync : out std_logic; -- sync signal to vga display
        o_blank : out std_logic; -- '1' when time to blank display
        o_row : out std_logic_vector(31 downto 0); -- index of current row (0 to g_VRES-1)
        o_col : out std_logic_vector(31 downto 0) -- index of current col (0 to g_HRES-1)
    );
end component;

component pixel_clock_wiz
    port(
        clk_in1 : in std_logic;
        clk_out1 : out std_logic        
    );
end component;

COMPONENT vio_0 --VGA Debugging
  PORT (
    clk : IN STD_LOGIC;
    probe_out0 : OUT STD_LOGIC_VECTOR(9 DOWNTO 0);
    probe_out1 : OUT STD_LOGIC_VECTOR(8 DOWNTO 0) 
  );
END COMPONENT;

COMPONENT vio_1 -- OScope Controls
  PORT (
    clk : IN STD_LOGIC;
    probe_out0 : OUT STD_LOGIC_VECTOR(31 DOWNTO 0) 
  );
END COMPONENT;

signal adc_data : std_logic_vector(15 downto 0);        -- data from XADC Wizard
signal pixel_clock : std_logic;                         -- VGA Pixel, generated clock (derived from onboard 100 MHz)
signal eoc : std_logic;                                 -- end-of-conversion signal from ADC
signal eoc_d : std_logic := '0';                        -- D-FF, buffered eoc. Needed for rising edge detection
signal eoc_re : std_logic := '0';                       -- end-of-conversion, rising edge

signal blank : std_logic;                               -- blank display if '1'
signal curr_row : std_logic_vector(31 downto 0);        -- current vga row (0 starts at the top of the display)
signal curr_col : std_logic_vector(31 downto 0);        -- current vga col (0 starts at the left of the display)

signal write_addr : std_logic_vector(natural(ceil(log2(real(XRES))))-1 downto 0) := (others=>'0');
signal read_addr : std_logic_vector(natural(ceil(log2(real(XRES))))-1 downto 0);
signal sample_ram_wea : std_logic := '0';
signal din, dout : std_logic_vector(DWIDTH-1 downto 0);
signal axis_resetn : std_logic := '1';

-- VGA Debug Signals
signal col_check : std_logic_vector(9 downto 0);
signal row_check : std_logic_vector(8 downto 0);

signal triggered : std_logic := '0';
signal scope_control : std_logic_vector(31 downto 0);
signal trigger_win_active : std_logic;                      -- '1' if signal input is within trigger_win += trigger level
alias trigger_level : std_logic_vector(DWIDTH-1 downto 0) is scope_control(DWIDTH-1 downto 0);
alias force_trigger : std_logic is scope_control(31);
alias write_display : std_logic is scope_control(30);
alias trigger_win : std_logic_vector(3 downto 0) is scope_control(29 downto 26);

signal reset_counter : unsigned(31 downto 0) := (others=>'0');
signal reset_stop, reset_start : integer;
constant SIM_RESETSTART : integer := 20;
constant SIM_RESETSTOP : integer := 30;
constant RESETSTART : integer := 24_000_000;
constant RESETSTOP : integer := 25_000_000;

attribute MARK_DEBUG : string;
attribute MARK_DEBUG of din : signal is "TRUE";
attribute MARK_DEBUG of dout : signal is "TRUE";
attribute MARK_DEBUG of blank : signal is "TRUE";
attribute MARK_DEBUG of eoc_re : signal is "TRUE";
attribute MARK_DEBUG of curr_row : signal is "TRUE";
attribute MARK_DEBUG of curr_col : signal is "TRUE";
attribute MARK_DEBUG of write_addr : signal is "TRUE";
attribute MARK_DEBUG of read_addr : signal is "TRUE";
attribute MARK_DEBUG of triggered : signal is "TRUE";
attribute MARK_DEBUG of trigger_level : signal is "TRUE";
attribute MARK_DEBUG of trigger_win_active : signal is "TRUE";

signal active : std_logic := '0'; --This is a temporary signal to help with ILA triggering
attribute MARK_DEBUG of active : signal is "TRUE";

begin

trigger_win_active <= '1' when (unsigned(din) <= (unsigned(trigger_win) + unsigned(trigger_level))) and (unsigned(din) >= (unsigned(trigger_level) - unsigned(trigger_win))) else '0';

reset_count_sim_gen : if SIMULATION_ENABLE = true generate
    reset_start <= SIM_RESETSTART;
    reset_stop <= SIM_RESETSTOP;
end generate;
reset_count_gen : if SIMULATION_ENABLE = false generate
    reset_start <= RESETSTART;
    reset_stop <= RESETSTOP;
end generate;

write_proc : process(pixel_clock) begin
    if rising_edge(pixel_clock) then
        eoc_d <= eoc;
        eoc_re <= eoc and not eoc_d;
        sample_ram_wea <= triggered or force_trigger;
        if (eoc_re = '1') then -- need to update write address
            din <= std_logic_vector(TEXT_START - unsigned(adc_data(adc_data'high downto adc_data'high - din'high)) - 1); --For starters, will just keep the N-upper bits to the sample ram. Future could allow different scaling based on user input
            if (unsigned(write_addr) >= XRES) then --need to reset address back to zero
                write_addr <= (others=>'0');
            else --need to increment write address
                write_addr <= std_logic_vector(unsigned(write_addr) + 1);
            end if;
        end if;        
    end if;
end process;

trigger_proc : process(pixel_clock) begin --test for using input of sample ram / possibly controlling write enable into the ram
    if rising_edge(pixel_clock) then        
        if (
            (
            (unsigned(curr_col) = 0)
           -- and (din = curr_row(din'range) )
            and (blank = '0') 
            and ( trigger_win_active = '1' ) --TODO, change to small window compare around trigger level
            )
            or (force_trigger = '1')
            ) then            
            triggered <= '1';
        elsif (unsigned(curr_col) >= XRES-1) then
            triggered <= '0';
        end if;
    end if;
end process;

--trigger_proc : process(pixel_clock) begin --ORIGINAL, using the OUTPUT of the sample ram
--    if rising_edge(pixel_clock) then
--        -- Future: curr_col = 0 -> change 0 to time offset of trigger
--        if (
--            (
--            (unsigned(curr_col) = 0)
--            and (dout_inverted = curr_row(dout'range) )
--            and (blank = '0') 
--            and ( unsigned(dout) >= unsigned(trigger_level) ) --TODO, change to small window compare around trigger level
--            )
--            or (force_trigger = '1')
--            ) then
            
--            triggered <= '1';
--        elsif (unsigned(curr_col) >= XRES-1) then
--            triggered <= '0';
--        end if;
--    end if;
--end process;

read_proc : process(pixel_clock) begin
-- This process reads the current value out of RAM based on the curr_col
-- if the value in the ram equals the curr_row and blank=='0', we will display a pixel on the screen
-- else we will display nothing
    if rising_edge(pixel_clock) then       
        read_addr <= curr_col(read_addr'range); --keep the lower bits of curr_col, future this won't be necessary
        if ( (dout = curr_row(dout'range)) and (blank = '0') and (unsigned(curr_row) < TEXT_START) and (write_display = '1' or triggered = '1')) then --Note, the output will be inverted since the row counting starts at the top of the display
            --Enable the pixel output
            vgaRed <= (others=>'1');
            vgaGreen <= (others=>'1');
            vgaBlue <= (others=>'1');
            active <= '1';
        else --Blank
            vgaRed <= (others=>'0');
            vgaGreen <= (others=>'0');
            vgaBlue <= (others=>'0');
            active <= '0';
        end if;
    end if;
end process;

axis_stream_reset_ctrl : process(pixel_clock) begin
    if rising_edge(pixel_clock) then        
        if (reset_counter > reset_start) and (reset_counter < reset_stop) then --assert reset
            axis_resetn <= '0';
            reset_counter <= reset_counter + 1;
        elsif (reset_counter <= reset_start) then --wait a bit before asserting reset
            axis_resetn <= '1';
            reset_counter <= reset_counter + 1;
        else
            axis_resetn <= '1';
        end if;
    end if;
end process;

--vga_test_proc : process(pixel_clock) begin
--    if rising_edge(pixel_clock) then
--        if ( ((curr_col(col_check'range) = col_check) or (curr_row(row_check'range) = row_check)) and (blank = '0') ) then
--            vgaRed <= (others=>'1');
--            vgaGreen <= (others=>'1');
--            vgaBlue <= (others=>'1');        
--        else
--            vgaRed <= (others=>'0');
--            vgaGreen <= (others=>'0');
--            vgaBlue <= (others=>'0');
--        end if;
--    end if;
--end process;

--vio_inst : vio_0
--  port map (
--    clk => pixel_clock,
--    probe_out0 => col_check,
--    probe_out1 => row_check
--  );

control_vio : vio_1 -- OScope Controls
  port map (
    clk => pixel_clock,
    probe_out0 => scope_control 
  );

clkgen : pixel_clock_wiz
    port map(
        clk_in1 => CLK100MHZ,
        clk_out1 => pixel_clock
    );

adc_inst : xadc_wiz_0
  port map (
    m_axis_tvalid => open,
    m_axis_tready => '1',
    m_axis_tdata => adc_data,
    m_axis_tid => open,
    m_axis_aclk => pixel_clock,
    s_axis_aclk => pixel_clock,
    m_axis_resetn => axis_resetn,
    vp_in => '0',
    vn_in => '0',
    vauxp6 => vauxp6,
    vauxn6 => vauxn6,
    channel_out => open,
    eoc_out => eoc,
    alarm_out => open,
    eos_out => open,
    busy_out => open 
  );

sample_ram : SDPRAM
    port map(
        clka => pixel_clock,
        ena => '1',
        wea => sample_ram_wea,
        addra => write_addr,
        dina => din,
        
        clkb => pixel_clock,
        enb => '1',
        addrb => read_addr,
        doutb => dout
    );

VGASyncsInst : VGASyncs
    port map (
        i_clock => pixel_clock,
        o_hsync => Hsync,
        o_vsync => Vsync,
        o_blank => blank,
        o_row => curr_row,
        o_col => curr_col
    );

end Behavioral;
