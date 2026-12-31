-------------------------------------------------------------------------------
-- SIMULATION-ONLY support files for COE758 Project 1 (not for synthesis)
--
-- 1. sim_ctl_pkg : global signal that lets the testbench play the role of
--                  the ChipScope VIO console (reset and CPU trigger).
-- 2. icon/ila/vio: empty stand-ins for the ChipScope IP cores, so the real,
--                  unmodified project1_top.vhd can be simulated.
-- 3. bram        : behavioural model of the CORE Generator Block Memory
--                  "bram" exactly as configured in ipcore_dir/bram.xco:
--                  single-port, 256 x 8, WRITE_FIRST, always enabled,
--                  no output registers (1-cycle synchronous read).
-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package sim_ctl_pkg is
    -- bit 0 = RESET (VIO ASYNC_OUT[0]), bit 1 = CPU TRIGGER (VIO ASYNC_OUT[1])
    signal vio_out_s : STD_LOGIC_VECTOR(1 downto 0) := "00";
end package sim_ctl_pkg;

-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity icon is
    Port (
        CONTROL0 : INOUT STD_LOGIC_VECTOR(35 downto 0);
        CONTROL1 : INOUT STD_LOGIC_VECTOR(35 downto 0)
    );
end icon;

architecture stub of icon is
begin
    CONTROL0 <= (others => 'Z');
    CONTROL1 <= (others => 'Z');
end stub;

-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity ila is
    Port (
        CONTROL : INOUT STD_LOGIC_VECTOR(35 downto 0);
        CLK     : IN    STD_LOGIC;
        DATA    : IN    STD_LOGIC_VECTOR(71 downto 0);
        TRIG0   : IN    STD_LOGIC_VECTOR(7 downto 0)
    );
end ila;

architecture stub of ila is
begin
    CONTROL <= (others => 'Z');
end stub;

-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.sim_ctl_pkg.all;

entity vio is
    Port (
        CONTROL   : INOUT STD_LOGIC_VECTOR(35 downto 0);
        ASYNC_IN  : IN    STD_LOGIC_VECTOR(7 downto 0);
        ASYNC_OUT : OUT   STD_LOGIC_VECTOR(1 downto 0)
    );
end vio;

architecture stub of vio is
begin
    CONTROL   <= (others => 'Z');
    ASYNC_OUT <= vio_out_s;          -- driven by the testbench
end stub;

-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity bram is
    Port (
        clka  : in  STD_LOGIC;
        wea   : in  STD_LOGIC_VECTOR(0 downto 0);
        addra : in  STD_LOGIC_VECTOR(7 downto 0);
        dina  : in  STD_LOGIC_VECTOR(7 downto 0);
        douta : out STD_LOGIC_VECTOR(7 downto 0)
    );
end bram;

architecture behavioural of bram is
    type mem_t is array (0 to 255) of STD_LOGIC_VECTOR(7 downto 0);
    signal mem  : mem_t := (others => (others => '0'));
    signal dout : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
begin
    process(clka)
    begin
        if rising_edge(clka) then
            if wea(0) = '1' then
                mem(to_integer(unsigned(addra))) <= dina;
                dout <= dina;                                   -- WRITE_FIRST
            else
                dout <= mem(to_integer(unsigned(addra)));       -- 1-cycle read
            end if;
        end if;
    end process;
    douta <= dout;
end behavioural;
