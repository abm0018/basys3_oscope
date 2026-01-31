library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use IEEE.MATH_REAL.ALL; --needed for ceil(log2(real())))
use IEEE.std_logic_textio.all; --needed for to_hstring (Note, need VHDL-2008)
use std.env.stop; --needed for stop

entity tb_top is
end tb_top;

architecture Behavioral of tb_top is

component top is
    generic(
        SIMULATION_ENABLE : boolean := true
    );
    port(
        vauxp6 : in std_logic;
        vauxn6 : in std_logic;
        CLK100MHZ : in std_logic;
        sw : in std_logic_vector(15 downto 0);
        LED : out std_logic_vector(15 downto 0);
        seg : out std_logic_vector(6 downto 0);
        btnC : in std_logic;
        btnU : in std_logic;
        btnL : in std_logic;
        btnR : in std_logic;
        btnD : in std_logic;
        JA : inout std_logic_vector(7 downto 0);
        JB : inout std_logic_vector(7 downto 0);
        JC : inout std_logic_vector(7 downto 0);
        vgaRed : out std_logic_vector(3 downto 0);
        vgaBlue : out std_logic_vector(3 downto 0);
        vgaGreen : out std_logic_vector(3 downto 0);
        Hsync : out std_logic;
        Vsync : out std_logic;
        RsRx : in std_logic;
        RxTx : out std_logic;
        PS2Clk : in std_logic;
        PS2Data : in std_logic
    );
end component;

signal red, green, blue : std_logic_vector(3 downto 0);
signal hsync, vsync : std_logic;
signal clk : std_logic := '0';
constant period : time := 10ns; --10 ns = 100 MHz

begin

process begin
    clk <= '1';
    wait for period / 2;
    clk <= '0';
    wait for period / 2;
--stop;
end process;

UUT : top
    port map (
        vauxp6 => '1',
        vauxn6 => '0',
        CLK100MHZ => clk,
        sw => (others=>'0'),
        LED => open,
        seg => open,
        btnC => '0',
        btnU => '0',
        btnL => '0',
        btnR => '0',
        btnD => '0',
        JA => open,
        JB => open,
        JC => open,
        vgaRed => red,
        vgaBlue => blue,
        vgaGreen => green,
        Hsync => hsync,
        Vsync => vsync,
        RsRx => '0',
        RxTx => open,
        PS2Clk => '0',
        PS2Data => '0'
    );

end Behavioral;
