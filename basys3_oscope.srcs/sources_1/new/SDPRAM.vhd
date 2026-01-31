----------------------------------------------------------------------------------
-- Engineer: Alex Mitchell
-- Create Date: 01/25/2026 04:47:22 PM
-- Module Name: SDPRAM - Behavioral
-- Tool Versions: Vivado 2025.1+
-- Description: Simple Dual-Port Block RAM, dual clocks
-- Optimized for high speed data streaming
-- based on https://docs.amd.com/r/en-US/ug901-vivado-synthesis/Simple-Dual-Port-Block-RAM-with-Dual-Clocks-VHDL
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use IEEE.MATH_REAL.ALL; --needed for ceil(log2(real())))

entity SDPRAM is
    Generic(
        g_DWIDTH : natural := 32; --Bits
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
end SDPRAM;

architecture Behavioral of SDPRAM is

type ram_type is array(g_DEPTH-1 downto 0) of std_logic_vector(g_DWIDTH-1 downto 0);
shared variable RAM : ram_type := (others=>(others=>'Z'));

type reg_array is array (integer range <>) of std_logic_vector(g_DWIDTH-1 downto 0);
type addr_array is array (integer range <>) of std_logic_vector(natural(ceil(log2(real(g_DEPTH))))-1 downto 0);

signal input_regs : reg_array(g_INPUTREGS-1 downto 0) := (others=>(others=>'Z'));
signal output_regs : reg_array(g_OUTPUTREGS-1 downto 0) := (others=>(others=>'Z'));

signal addra_regs : addr_array(g_INPUTREGS-1 downto 0) := (others=>(others=>'0'));
signal addrb_regs : addr_array(g_OUTPUTREGS-1 downto 0) := (others=>(others=>'0'));

alias write_address : std_logic_vector(natural(ceil(log2(real(g_DEPTH))))-1 downto 0) is addra_regs(g_INPUTREGS-1);
alias read_address : std_logic_vector(natural(ceil(log2(real(g_DEPTH))))-1 downto 0) is addrb_regs(g_OUTPUTREGS-1);

signal wea_shiftreg : std_logic_vector(g_INPUTREGS-1 downto 0) := (others=>'0');

signal read_clock : std_logic;

attribute ram_style : string;
attribute ram_style of RAM : variable is g_RAMSTYLE;

begin

readclk_uram_gen : if ((g_RAMSTYLE = "ULTRA") or (g_RAMSTYLE = "ultra")) generate --URAM
    read_clock <= clka; --UltraRAM only has a single clock
end generate readclk_uram_gen;

readclk_gen : if not ((g_RAMSTYLE = "ULTRA") or (g_RAMSTYLE = "ultra")) generate --Every other RAM type
    read_clock <= clkb; --UltraRAM only has a single clock
end generate readclk_gen;

input_regs_proc : process(clka) begin
    if rising_edge(clka) then
        input_regs(0) <= dina;
        addra_regs(0) <= addra;
        wea_shiftreg(0) <= wea;
        
        for i in 1 to g_INPUTREGS - 1 loop
            input_regs(i) <= input_regs(i-1);
            addra_regs(i) <= addra_regs(i-1);
            wea_shiftreg(i) <= wea_shiftreg(i-1);
        end loop;
    end if;
end process;

output_regs_proc : process(read_clock) begin
    if rising_edge(read_clock) then
        doutb <= output_regs(0);
        addrb_regs(0) <= addrb;
        
        for i in 1 to g_OUTPUTREGS - 1 loop
            output_regs(i-1) <= output_regs(i);
            addrb_regs(i) <= addrb_regs(i-1);
        end loop;
    end if;
end process;

write_process : process(clka) begin
    if rising_edge(clka) then
        if (ena = '1' and wea_shiftreg(g_INPUTREGS-1) = '1') then
            RAM(to_integer(unsigned(write_address))) := input_regs(g_INPUTREGS-1);
        end if;
    end if;
end process;

read_process : process(read_clock) begin
    if rising_edge(read_clock) then
        if (enb = '1') then
            output_regs(g_OUTPUTREGS-1) <= RAM(to_integer(unsigned(read_address)));
        end if;
    end if;
end process;

end Behavioral;
