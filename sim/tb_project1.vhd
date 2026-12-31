-------------------------------------------------------------------------------
-- COE758 Project 1 - functional simulation testbench (VHDL-2008)
--
-- Simulates the UNMODIFIED project1_top.vhd. The testbench plays the role of
-- the ChipScope VIO console: one reset pulse, then one CPU trigger per
-- transaction, waiting for cpu_rdy between transactions (same procedure as
-- the hardware test). For every transaction it reports:
--   * cycles from the first clock edge that samples cpu_cs = '1' to the first
--     edge that samples cpu_rdy = '1' again (same endpoints as the ChipScope
--     O/X cursor measurements), and
--   * the cache SRAM output when the transaction completes (read data).
-- It also logs every main-memory write (memstrb = 1, wr_rd = 1), which shows
-- the write-back data directly, and self-checks against expected values.
-------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use std.textio.all;
use work.sim_ctl_pkg.all;

entity tb_project1 is
end tb_project1;

architecture sim of tb_project1 is

    constant TCLK : time := 20 ns;                 -- 50 MHz, as on the board
    signal clk    : STD_LOGIC := '0';
    signal done   : boolean := false;
    signal cycle  : natural := 0;

    type int_arr is array (1 to 8) of integer;
    type slv_arr is array (1 to 8) of STD_LOGIC_VECTOR(7 downto 0);
    -- expected cycle counts: 3/4/100/228 were measured on the FPGA with
    -- ChipScope; 99 (T1) and 227 (T7) are the FSM's prediction.
    constant EXP_CYC  : int_arr := (99, 3, 4, 4, 100, 100, 227, 228);
    constant EXP_READ : slv_arr := (x"AA", x"BB", x"AA", x"BB", x"00", x"00", x"CC", x"00");

    function hex(v : STD_LOGIC_VECTOR) return string is
        constant H : string(1 to 16) := "0123456789ABCDEF";
        variable r : string(1 to v'length / 4);
        variable n : integer;
    begin
        for i in 0 to v'length / 4 - 1 loop
            n := to_integer(unsigned(v(v'low + 4 * i + 3 downto v'low + 4 * i)));
            r(r'length - i) := H(n + 1);
        end loop;
        return r;
    end function;

begin

    clk <= not clk after TCLK / 2 when not done else '0';

    DUT : entity work.project1_top port map (clk => clk);

    count : process(clk)
    begin
        if rising_edge(clk) then
            cycle <= cycle + 1;
        end if;
    end process;

    MON : block
        alias cpu_cs   is <<signal .tb_project1.DUT.cpu_cs        : STD_LOGIC>>;
        alias cpu_rdy  is <<signal .tb_project1.DUT.cpu_rdy       : STD_LOGIC>>;
        alias cpu_addr is <<signal .tb_project1.DUT.cpu_addr      : STD_LOGIC_VECTOR(15 downto 0)>>;
        alias cpu_wr   is <<signal .tb_project1.DUT.cpu_wr_rd     : STD_LOGIC>>;
        alias sram_do  is <<signal .tb_project1.DUT.sram_dout     : STD_LOGIC_VECTOR(7 downto 0)>>;
        alias sd_addr  is <<signal .tb_project1.DUT.sdram_addr    : STD_LOGIC_VECTOR(15 downto 0)>>;
        alias sd_wr    is <<signal .tb_project1.DUT.sdram_wr_rd   : STD_LOGIC>>;
        alias sd_strb  is <<signal .tb_project1.DUT.sdram_memstrb : STD_LOGIC>>;
        alias sd_din   is <<signal .tb_project1.DUT.sdram_din     : STD_LOGIC_VECTOR(7 downto 0)>>;
        alias dbg_hit  is <<signal .tb_project1.DUT.dbg_hit       : STD_LOGIC>>;
        alias dbg_dirty is <<signal .tb_project1.DUT.dbg_dirty    : STD_LOGIC>>;
        alias dbg_valid is <<signal .tb_project1.DUT.dbg_valid    : STD_LOGIC>>;

    begin
        -- log every main-memory write performed by the SDRAM controller path
        memlog : process(clk)
            variable l : line;
        begin
            if rising_edge(clk) then
                if sd_strb = '1' and sd_wr = '1' then
                    write(l, string'("    main-memory WRITE  addr=0x") & hex(sd_addr) &
                             "  data=0x" & hex(sd_din));
                    writeline(output, l);
                end if;
            end if;
        end process;

        stim : process
            variable c0, c1, errors : integer := 0;
            variable l : line;
        begin
            -- reset (VIO ASYNC_OUT[0] pulse)
            vio_out_s <= "01";
            for i in 1 to 5 loop wait until rising_edge(clk); end loop;
            vio_out_s <= "00";
            for i in 1 to 5 loop wait until rising_edge(clk); end loop;

            for t in 1 to 8 loop
                -- CPU trigger (VIO ASYNC_OUT[1] pulse)
                vio_out_s <= "10";
                for i in 1 to 3 loop wait until rising_edge(clk); end loop;
                vio_out_s <= "00";

                -- first edge that samples cpu_cs = '1' (ChipScope trigger, sample 0)
                loop
                    wait until rising_edge(clk);
                    exit when cpu_cs = '1';
                end loop;
                c0 := cycle;
                write(l, string'("T") & integer'image(t) & "  CPU addr=0x" & hex(cpu_addr));
                if cpu_wr = '1' then write(l, string'("  WRITE")); else write(l, string'("  READ ")); end if;
                writeline(output, l);

                -- wait for cpu_rdy to drop, then for the first edge sampling it high
                loop
                    wait until rising_edge(clk);
                    exit when cpu_rdy = '0';
                end loop;
                wait until rising_edge(clk);
                if dbg_hit = '1' then
                    write(l, string'("    COMPARE: HIT"));
                elsif dbg_valid = '1' and dbg_dirty = '1' then
                    write(l, string'("    COMPARE: MISS, victim valid+dirty -> write-back + refill"));
                else
                    write(l, string'("    COMPARE: MISS, victim invalid/clean -> refill only"));
                end if;
                writeline(output, l);
                loop
                    exit when cpu_rdy = '1';
                    wait until rising_edge(clk);
                end loop;
                c1 := cycle;       -- edge index; cycle updates one delta after the edge
                write(l, string'("    cycles CS->RDY = ") & integer'image(c1 - c0) &
                         " (" & integer'image((c1 - c0) * 20) & " ns)" &
                         "   SRAM dout = 0x" & hex(sram_do));
                writeline(output, l);
                if (c1 - c0) /= EXP_CYC(t) then
                    errors := errors + 1;
                    write(l, string'("    ** cycle count differs from expected ") & integer'image(EXP_CYC(t)));
                    writeline(output, l);
                end if;
                if sram_do /= EXP_READ(t) then
                    errors := errors + 1;
                    write(l, string'("    ** SRAM dout differs from expected 0x") & hex(EXP_READ(t)));
                    writeline(output, l);
                end if;

                for i in 1 to 12 loop wait until rising_edge(clk); end loop;
            end loop;

            write(l, string'("SIMULATION DONE, errors = ") & integer'image(errors));
            writeline(output, l);
            done <= true;
            wait;
        end process;
    end block MON;

end sim;
