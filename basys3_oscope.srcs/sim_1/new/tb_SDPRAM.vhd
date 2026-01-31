library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use IEEE.std_logic_textio.all; --needed for to_hstring (Note, need VHDL-2008)
use std.env.stop; --needed for stop

use IEEE.MATH_REAL.ALL; --needed for ceil(log2(real())))

entity tb_SDPRAM is
end tb_SDPRAM;

architecture Behavioral of tb_SDPRAM is

constant DEPTH : natural := 16;
constant DWIDTH : natural := 8;

component SDPRAM is
    Generic(
        g_DWIDTH : natural := DWIDTH; --Bits
        g_DEPTH : natural := DEPTH; --Words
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

signal clka, clkb : std_logic := '0';
constant period : time := 10ns;

signal addra : std_logic_vector( natural(ceil(log2(real(DEPTH))))-1 downto 0) := (others=>'0');
signal addrb : std_logic_vector( natural(ceil(log2(real(DEPTH))))-1 downto 0) := (others=>'0');
signal din : std_logic_vector(DWIDTH-1 downto 0) := (others=>'0');
signal dout : std_logic_vector(DWIDTH-1 downto 0);
signal wea : std_logic := '0';

signal zero_check : boolean := true; --true if passed, false if failed
signal data_check : boolean := true;

begin

clkb <= clka;

process begin
    for i in 0 to DEPTH loop --Clear the RAM, write depth, num words
        din <= (others=>'0');
        addra <= std_logic_vector(to_unsigned(i, addra'length));
        wea <= '1';
        clka <= '1'; wait for period / 2;
        clka <= '0'; wait for period / 2;
    end loop;
    
    wea <= '0';
    clka <= '1'; wait for period / 2;
    clka <= '0'; wait for period / 2;
    
    for i in 0 to DEPTH loop --Read the ram, verify empty
        addrb <= std_logic_vector(to_unsigned(i, addrb'length));
        clka <= '1'; wait for period / 2;
        clka <= '0'; wait for period / 2;
        
        if (dout /= x"00") then
            report "Zero Check Error, Addr: " & integer'image(i) & " Value: " & to_hstring(dout);
            zero_check <= false;
        end if;
    end loop;
    
    for i in 0 to DEPTH loop --Load the ram with a counter
        din <= std_logic_vector(to_unsigned(i, din'length));
        addra <= std_logic_vector(to_unsigned(i, addra'length));
        wea <= '1';
        clka <= '1'; wait for period / 2;
        clka <= '0'; wait for period / 2;
    end loop;    
    
    wea <= '0';
    clka <= '1'; wait for period / 2;
    clka <= '0'; wait for period / 2;
        
    for i in 0 to DEPTH+4 loop --Read the ram, verify data matches written values
        addrb <= std_logic_vector(to_unsigned(i, addrb'length));
        clka <= '1'; wait for period / 2;
        clka <= '0'; wait for period / 2;
        
        if (dout /= std_logic_vector(to_unsigned(i, dout'length))) then
            report "Data Check Error, Addr: " & integer'image(i) & " Value: " & to_hstring(dout);
            data_check <= false;
        end if;
    end loop;

report "Zero Check Pass Status: " & boolean'image(zero_check);
report "Data Check Pass Status: " & boolean'image(data_check);
stop;
end process;

UUT : SDPRAM
    port map(
        clka => clka,
        ena => '1',
        wea => wea,
        addra => addra,
        dina => din,        
        clkb => clkb,    
        enb => '1',
        addrb => addrb,
        doutb => dout
    );

end Behavioral;
