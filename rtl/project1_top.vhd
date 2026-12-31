library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;


entity project1_top is

    Port (
        clk : in STD_LOGIC
    );

end project1_top;


architecture Behavioral of project1_top is


    -- CPU_gen
    component CPU_gen
        Port (
            clk     : in  STD_LOGIC;
            rst     : in  STD_LOGIC;
            trig    : in  STD_LOGIC;

            Address : out STD_LOGIC_VECTOR(15 downto 0);
            wr_rd   : out STD_LOGIC;
            cs      : out STD_LOGIC;
            DOut    : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- Cache Controller
     
    component cache_controller
        Port (
            clk             : in  STD_LOGIC;
            rst             : in  STD_LOGIC;

            cpu_cs          : in  STD_LOGIC;
            cpu_wr_rd       : in  STD_LOGIC;
            cpu_addr        : in  STD_LOGIC_VECTOR(15 downto 0);

            cpu_rdy         : out STD_LOGIC;

            sram_addr       : out STD_LOGIC_VECTOR(7 downto 0);
            sram_wen        : out STD_LOGIC;
            din_sel         : out STD_LOGIC;

            sdram_addr      : out STD_LOGIC_VECTOR(15 downto 0);
            sdram_wr_rd     : out STD_LOGIC;
            sdram_memstrb   : out STD_LOGIC;

            dbg_state       : out STD_LOGIC_VECTOR(3 downto 0);
            dbg_word_cnt    : out STD_LOGIC_VECTOR(4 downto 0);
            dbg_hit         : out STD_LOGIC;
            dbg_valid       : out STD_LOGIC;
            dbg_dirty       : out STD_LOGIC;
            dbg_stored_tag  : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- Cache BlockRAM
     
    component bram
        Port (
            clka  : in  STD_LOGIC;

            wea   : in  STD_LOGIC_VECTOR(0 downto 0);

            addra : in  STD_LOGIC_VECTOR(7 downto 0);

            dina  : in  STD_LOGIC_VECTOR(7 downto 0);

            douta : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- SDRAM Controller
     
    component sdram_controller
        Port (
            addr       : in  STD_LOGIC_VECTOR(15 downto 0);
            wr_rd      : in  STD_LOGIC;
            memstrb    : in  STD_LOGIC;

            din        : in  STD_LOGIC_VECTOR(7 downto 0);
            dout       : out STD_LOGIC_VECTOR(7 downto 0);

            mem_en     : out STD_LOGIC;
            mem_we     : out STD_LOGIC;

            mem_addr   : out STD_LOGIC_VECTOR(14 downto 0);

            mem_din    : out STD_LOGIC_VECTOR(7 downto 0);
            mem_dout   : in  STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- Main Memory
     
    component main_memory
        Port (
            clk   : in  STD_LOGIC;

            en    : in  STD_LOGIC;
            we    : in  STD_LOGIC;

            addr  : in  STD_LOGIC_VECTOR(14 downto 0);

            din   : in  STD_LOGIC_VECTOR(7 downto 0);
            dout  : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- ChipScope ICON
     
    component icon
        Port (
            CONTROL0 : INOUT STD_LOGIC_VECTOR(35 downto 0);
            CONTROL1 : INOUT STD_LOGIC_VECTOR(35 downto 0)
        );
    end component;


     
    -- ChipScope ILA
     
    component ila
        Port (
            CONTROL : INOUT STD_LOGIC_VECTOR(35 downto 0);
            CLK     : IN    STD_LOGIC;
            DATA    : IN    STD_LOGIC_VECTOR(71 downto 0);
            TRIG0   : IN    STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;


     
    -- ChipScope VIO
     
    component vio
        Port (
            CONTROL   : INOUT STD_LOGIC_VECTOR(35 downto 0);
            ASYNC_IN  : IN    STD_LOGIC_VECTOR(7 downto 0);
            ASYNC_OUT : OUT   STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;


     
    -- VIO reset and trigger
     
    signal rst_internal  : STD_LOGIC;
    signal trig_internal : STD_LOGIC;


     
    -- CPU signals
     
    signal cpu_addr       : STD_LOGIC_VECTOR(15 downto 0);
    signal cpu_wr_rd      : STD_LOGIC;
    signal cpu_cs         : STD_LOGIC;
    signal cpu_dout       : STD_LOGIC_VECTOR(7 downto 0);

    signal cpu_rdy        : STD_LOGIC;


     
    -- Save CPU write data when request begins
     
    signal cpu_write_data : STD_LOGIC_VECTOR(7 downto 0)
                            := (others => '0');

    signal cpu_cs_prev    : STD_LOGIC := '0';


     
    -- Cache SRAM signals
     
    signal sram_addr      : STD_LOGIC_VECTOR(7 downto 0);

    signal sram_wen       : STD_LOGIC;
    signal sram_we_vec    : STD_LOGIC_VECTOR(0 downto 0);

    signal sram_din       : STD_LOGIC_VECTOR(7 downto 0);
    signal sram_dout      : STD_LOGIC_VECTOR(7 downto 0);

    signal din_sel        : STD_LOGIC;


     
    -- Cache Controller <-> SDRAM Controller
     
    signal sdram_addr     : STD_LOGIC_VECTOR(15 downto 0);
    signal sdram_wr_rd    : STD_LOGIC;
    signal sdram_memstrb  : STD_LOGIC;

    signal sdram_din      : STD_LOGIC_VECTOR(7 downto 0);
    signal sdram_dout     : STD_LOGIC_VECTOR(7 downto 0);


     
    -- SDRAM Controller <-> Main Memory
     
    signal mem_en         : STD_LOGIC;
    signal mem_we         : STD_LOGIC;

    signal mem_addr       : STD_LOGIC_VECTOR(14 downto 0);

    signal mem_din        : STD_LOGIC_VECTOR(7 downto 0);
    signal mem_dout       : STD_LOGIC_VECTOR(7 downto 0);


     
    -- Cache debug signals
     
    signal dbg_state       : STD_LOGIC_VECTOR(3 downto 0);
    signal dbg_word_cnt    : STD_LOGIC_VECTOR(4 downto 0);

    signal dbg_hit         : STD_LOGIC;
    signal dbg_valid       : STD_LOGIC;
    signal dbg_dirty       : STD_LOGIC;

    signal dbg_stored_tag  : STD_LOGIC_VECTOR(7 downto 0);


     
    -- ChipScope connections
     
    signal control0 : STD_LOGIC_VECTOR(35 downto 0);
    signal control1 : STD_LOGIC_VECTOR(35 downto 0);

    signal ila_data : STD_LOGIC_VECTOR(71 downto 0);
    signal ila_trig : STD_LOGIC_VECTOR(7 downto 0);

    signal vio_in   : STD_LOGIC_VECTOR(7 downto 0);
    signal vio_out  : STD_LOGIC_VECTOR(1 downto 0);


begin


     
    -- VIO OUTPUTS
    -- vio_out(0) = RESET
    -- vio_out(1) = CPU TRIGGER
     
    rst_internal  <= vio_out(0);
    trig_internal <= vio_out(1);


     
    -- GIVEN CPU TRANSACTION GENERATOR
     
    CPU_INST : CPU_gen
        port map (
            clk     => clk,
            rst     => rst_internal,
            trig    => trig_internal,

            Address => cpu_addr,
            wr_rd   => cpu_wr_rd,
            cs      => cpu_cs,
            DOut    => cpu_dout
        );


     
    -- Save CPU write data on rising edge of CS
     
    process(clk, rst_internal)
    begin

        if rst_internal = '1' then

            cpu_cs_prev     <= '0';
            cpu_write_data  <= (others => '0');

        elsif rising_edge(clk) then

            cpu_cs_prev <= cpu_cs;

            if cpu_cs = '1' and cpu_cs_prev = '0' then

                cpu_write_data <= cpu_dout;

            end if;

        end if;

    end process;


     
    -- CACHE CONTROLLER
     
    CACHE_CTRL_INST : cache_controller
        port map (
            clk             => clk,
            rst             => rst_internal,

            cpu_cs          => cpu_cs,
            cpu_wr_rd       => cpu_wr_rd,
            cpu_addr        => cpu_addr,

            cpu_rdy         => cpu_rdy,

            sram_addr       => sram_addr,
            sram_wen        => sram_wen,

            din_sel         => din_sel,

            sdram_addr      => sdram_addr,
            sdram_wr_rd     => sdram_wr_rd,
            sdram_memstrb   => sdram_memstrb,

            dbg_state       => dbg_state,
            dbg_word_cnt    => dbg_word_cnt,

            dbg_hit         => dbg_hit,
            dbg_valid       => dbg_valid,
            dbg_dirty       => dbg_dirty,

            dbg_stored_tag  => dbg_stored_tag
        );


     
    -- CACHE SRAM INPUT MUX
    -- din_sel = 0: CPU write data
    -- din_sel = 1: Main Memory refill data
     
    sram_din <= cpu_write_data
                when din_sel = '0'
                else sdram_dout;


     
    -- Convert WEN into BlockRAM vector
     
    sram_we_vec(0) <= sram_wen;


     
    -- CACHE SRAM
     
    SRAM_INST : bram
        port map (
            clka  => clk,

            wea   => sram_we_vec,

            addra => sram_addr,

            dina  => sram_din,

            douta => sram_dout
        );


     
    -- Dirty write-back data:
    -- Cache SRAM -> SDRAM Controller
     
    sdram_din <= sram_dout;


     
    -- SDRAM CONTROLLER
     
    SDRAM_CTRL_INST : sdram_controller
        port map (
            addr       => sdram_addr,
            wr_rd      => sdram_wr_rd,
            memstrb    => sdram_memstrb,

            din        => sdram_din,
            dout       => sdram_dout,

            mem_en     => mem_en,
            mem_we     => mem_we,

            mem_addr   => mem_addr,

            mem_din    => mem_din,
            mem_dout   => mem_dout
        );


     
    -- MAIN MEMORY
     
    MAIN_MEM_INST : main_memory
        port map (
            clk   => clk,

            en    => mem_en,
            we    => mem_we,

            addr  => mem_addr,

            din   => mem_din,
            dout  => mem_dout
        );


     
    -- CHIPSCOPE ICON
    -- CONTROL0 -> ILA
    -- CONTROL1 -> VIO
     
    ICON_INST : icon
        port map (
            CONTROL0 => control0,
            CONTROL1 => control1
        );


     
    -- ILA DATA BUS
    -- Total width = 72 bits
     

    -- CPU Address
    ila_data(15 downto 0) <= cpu_addr;

    -- CPU controls
    ila_data(16) <= cpu_wr_rd;
    ila_data(17) <= cpu_cs;
    ila_data(18) <= cpu_rdy;

    -- FSM state
    ila_data(22 downto 19) <= dbg_state;

    -- 32-byte transfer counter
    ila_data(27 downto 23) <= dbg_word_cnt;

    -- Cache status
    ila_data(28) <= dbg_hit;
    ila_data(29) <= dbg_valid;
    ila_data(30) <= dbg_dirty;

    -- Stored cache tag
    ila_data(38 downto 31) <= dbg_stored_tag;

    -- Cache SRAM address
    ila_data(46 downto 39) <= sram_addr;

    -- Cache SRAM write enable
    ila_data(47) <= sram_wen;

    -- Cache SRAM output data
    ila_data(55 downto 48) <= sram_dout;

    -- Main-memory address
    ila_data(71 downto 56) <= sdram_addr;


     
    -- ILA TRIGGER BUS
     
    ila_trig(0) <= cpu_cs;
    ila_trig(1) <= cpu_rdy;
    ila_trig(2) <= dbg_hit;
    ila_trig(3) <= dbg_dirty;
    ila_trig(4) <= sram_wen;
    ila_trig(5) <= sdram_memstrb;
    ila_trig(6) <= sdram_wr_rd;
    ila_trig(7) <= din_sel;


     
    -- ILA INSTANCE
     
    ILA_INST : ila
        port map (
            CONTROL => control0,

            CLK     => clk,

            DATA    => ila_data,

            TRIG0   => ila_trig
        );


     
    -- VIO INPUT BUS
    -- These signals are visible in the VIO console.
     
    vio_in(0) <= cpu_rdy;
    vio_in(1) <= dbg_hit;
    vio_in(2) <= dbg_valid;
    vio_in(3) <= dbg_dirty;
    vio_in(4) <= cpu_cs;
    vio_in(5) <= sram_wen;
    vio_in(6) <= sdram_memstrb;
    vio_in(7) <= sdram_wr_rd;


     
    -- VIO INSTANCE
     
    VIO_INST : vio
        port map (
            CONTROL   => control1,

            ASYNC_IN  => vio_in,

            ASYNC_OUT => vio_out
        );


end Behavioral;