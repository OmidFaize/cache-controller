library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity cache_controller is
    Port (
        -- Global
        clk             : in  STD_LOGIC;
        rst             : in  STD_LOGIC;

        -- CPU interface
        cpu_cs          : in  STD_LOGIC;
        cpu_wr_rd       : in  STD_LOGIC;
        cpu_addr        : in  STD_LOGIC_VECTOR(15 downto 0);
        cpu_rdy         : out STD_LOGIC;

        -- Cache SRAM / BlockRAM control
        sram_addr       : out STD_LOGIC_VECTOR(7 downto 0);
        sram_wen        : out STD_LOGIC;
        din_sel         : out STD_LOGIC;

        -- SDRAM controller interface
        sdram_addr      : out STD_LOGIC_VECTOR(15 downto 0);
        sdram_wr_rd     : out STD_LOGIC;
        sdram_memstrb   : out STD_LOGIC;

        -- Debug signals for ChipScope
        dbg_state       : out STD_LOGIC_VECTOR(3 downto 0);
        dbg_word_cnt    : out STD_LOGIC_VECTOR(4 downto 0);
        dbg_hit         : out STD_LOGIC;
        dbg_valid       : out STD_LOGIC;
        dbg_dirty       : out STD_LOGIC;
        dbg_stored_tag  : out STD_LOGIC_VECTOR(7 downto 0)
    );
end cache_controller;


architecture Behavioral of cache_controller is

    -- FSM states

    type state_type is (
        IDLE,
        COMPARE,

        HIT_WRITE,
        HIT_READ_ADDR,
        HIT_READ_WAIT,

        WB_BRAM_ADDR,
        WB_BRAM_WAIT,
        WB_MEM_PREP,
        WB_MEM_STROBE,

        FILL_MEM_PREP,
        FILL_MEM_STROBE,
        FILL_BRAM_WRITE
    );

    signal state : state_type := IDLE;


     
    -- Address Word Register
    signal awr : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');

    -- Latched operation:
    -- 0 = read
    -- 1 = write
    signal op_reg : STD_LOGIC := '0';


     
    -- Rising-edge detector for CPU CS
     
    signal cs_prev : STD_LOGIC := '0';


     
    -- Cache metadata
    --
    -- 8 cache lines
    -- each line contains:
    -- Valid
    -- Dirty
    -- 8-bit Tag
     
    type tag_array_type is array (0 to 7)
        of STD_LOGIC_VECTOR(7 downto 0);

    signal tag_array : tag_array_type :=
        (others => (others => '0'));

    signal valid_bits : STD_LOGIC_VECTOR(7 downto 0) :=
        (others => '0');

    signal dirty_bits : STD_LOGIC_VECTOR(7 downto 0) :=
        (others => '0');


     
    -- Address decoding
     
    signal cache_index : integer range 0 to 7;

    signal stored_tag : STD_LOGIC_VECTOR(7 downto 0);
    signal tag_match  : STD_LOGIC;
    signal cache_hit  : STD_LOGIC;


     
    -- Counter used during 32-byte block transfers
     
    signal word_cnt : unsigned(4 downto 0) :=
        (others => '0');


begin

     
    -- Decode AWR
    -- AWR[15:8] = Tag
    -- AWR[7:5]  = Index
    -- AWR[4:0]  = Offset
     
    cache_index <= to_integer(unsigned(awr(7 downto 5)));

    stored_tag <= tag_array(cache_index);


     
    -- Hit detection
     
    tag_match <= '1'
        when stored_tag = awr(15 downto 8)
        else '0';

    cache_hit <= tag_match and valid_bits(cache_index);


     
    -- Debug signals
     
    dbg_word_cnt   <= std_logic_vector(word_cnt);
    dbg_hit        <= cache_hit;
    dbg_valid      <= valid_bits(cache_index);
    dbg_dirty      <= dirty_bits(cache_index);
    dbg_stored_tag <= stored_tag;


     
    -- Encode FSM state for ChipScope
     
    process(state)
    begin

        case state is

            when IDLE =>
                dbg_state <= "0000";

            when COMPARE =>
                dbg_state <= "0001";

            when HIT_WRITE =>
                dbg_state <= "0010";

            when HIT_READ_ADDR =>
                dbg_state <= "0011";

            when HIT_READ_WAIT =>
                dbg_state <= "0100";

            when WB_BRAM_ADDR =>
                dbg_state <= "0101";

            when WB_BRAM_WAIT =>
                dbg_state <= "0110";

            when WB_MEM_PREP =>
                dbg_state <= "0111";

            when WB_MEM_STROBE =>
                dbg_state <= "1000";

            when FILL_MEM_PREP =>
                dbg_state <= "1001";

            when FILL_MEM_STROBE =>
                dbg_state <= "1010";

            when FILL_BRAM_WRITE =>
                dbg_state <= "1011";

        end case;

    end process;


     
    -- STATE REGISTER + CACHE METADATA UPDATES
     
    process(clk, rst)
    begin

        if rst = '1' then

            state      <= IDLE;

            awr        <= (others => '0');
            op_reg     <= '0';

            cs_prev    <= '0';

            word_cnt   <= (others => '0');

            valid_bits <= (others => '0');
            dirty_bits <= (others => '0');

            tag_array  <= (others => (others => '0'));


        elsif rising_edge(clk) then

                      
            -- Save previous CS value for rising-edge detection
                      
            cs_prev <= cpu_cs;


            case state is

                         
                -- IDLE
                         
                when IDLE =>

                    -- Detect rising edge of CPU CS
                    if cpu_cs = '1' and cs_prev = '0' then

                        -- Latch CPU request
                        awr    <= cpu_addr;
                        op_reg <= cpu_wr_rd;

                        state <= COMPARE;

                    end if;


                         
                -- COMPARE
                         
                when COMPARE =>

                    if cache_hit = '1' then

                                
                        -- CACHE HIT
                                
                        if op_reg = '1' then

                            -- CPU write
                            state <= HIT_WRITE;

                        else

                            -- CPU read
                            state <= HIT_READ_ADDR;

                        end if;


                    else

                                
                        -- CACHE MISS
                                

                        word_cnt <= (others => '0');

                        -- Dirty only matters if the line is valid.
                        if valid_bits(cache_index) = '1'
                           and dirty_bits(cache_index) = '1' then

                            -- Dirty miss:
                            -- write old block back first.
                            state <= WB_BRAM_ADDR;

                        else

                            -- Empty line or clean miss:
                            -- directly fetch the new block.
                            state <= FILL_MEM_PREP;

                        end if;

                    end if;



                -- WRITE HIT
                -- SRAM WEN is asserted combinationally while in
                -- this state. The BRAM write occurs on this edge.

                when HIT_WRITE =>

                    valid_bits(cache_index) <= '1';
                    dirty_bits(cache_index) <= '1';

                    state <= IDLE;



                -- READ HIT:
                -- first put address on BlockRAM

                when HIT_READ_ADDR =>

                    state <= HIT_READ_WAIT;



                -- Wait one clock for synchronous BlockRAM output.

                when HIT_READ_WAIT =>

                    state <= IDLE;



                -- DIRTY MISS:
                -- put victim SRAM address on BlockRAM.

                when WB_BRAM_ADDR =>

                    state <= WB_BRAM_WAIT;



                -- Wait for synchronous BRAM read data.

                when WB_BRAM_WAIT =>

                    state <= WB_MEM_PREP;



                -- Give SDRAM address/data/control one clock to settle.

                when WB_MEM_PREP =>

                    state <= WB_MEM_STROBE;



                -- Pulse MEMSTRB for this byte.

                when WB_MEM_STROBE =>

                    if word_cnt = 31 then

                        word_cnt <= (others => '0');

                        -- Old block is now written back.
                        -- Start fetching requested block.
                        state <= FILL_MEM_PREP;

                    else

                        word_cnt <= word_cnt + 1;

                        -- Read next byte from cache SRAM.
                        state <= WB_BRAM_ADDR;

                    end if;



                -- REFILL:
                -- Place SDRAM read address on bus.

                when FILL_MEM_PREP =>

                    state <= FILL_MEM_STROBE;



                -- Pulse MEMSTRB to request one byte.

                when FILL_MEM_STROBE =>

                    state <= FILL_BRAM_WRITE;



                -- SDRAM DOUT is routed into SRAM DIN.
                -- SRAM WEN is asserted in this state.

                when FILL_BRAM_WRITE =>

                    if word_cnt = 31 then

                                
                        -- Whole 32-byte block has now been loaded.
                                
                        tag_array(cache_index)
                            <= awr(15 downto 8);

                        valid_bits(cache_index)
                            <= '1';

                        -- Newly fetched block is clean.
                        dirty_bits(cache_index)
                            <= '0';

                        word_cnt <= (others => '0');


                                
                        -- Now perform the CPU operation that originally
                        -- caused the miss.
                                
                        if op_reg = '1' then

                            state <= HIT_WRITE;

                        else

                            state <= HIT_READ_ADDR;

                        end if;


                    else

                        word_cnt <= word_cnt + 1;

                        state <= FILL_MEM_PREP;

                    end if;


            end case;

        end if;

    end process;


     
    -- OUTPUT / DATAPATH CONTROL
     
    process(
        state,
        awr,
        word_cnt,
        stored_tag
    )
    begin


        -- Defaults


        cpu_rdy       <= '0';

        sram_addr     <= awr(7 downto 0);
        sram_wen      <= '0';

        -- 0 = CPU write data
        -- 1 = SDRAM DOUT
        din_sel       <= '0';


        -- Default memory address is requested block
        sdram_addr <=
            awr(15 downto 8)
            & awr(7 downto 5)
            & std_logic_vector(word_cnt);

        -- 0 = read
        -- 1 = write
        sdram_wr_rd   <= '0';

        sdram_memstrb <= '0';


        case state is

                      
            -- IDLE
                      
            when IDLE =>

                cpu_rdy <= '1';


                      
            -- COMPARE
                      
            when COMPARE =>

                null;


                      
            -- CPU WRITE HIT
                      
            when HIT_WRITE =>

                -- Index + Offset
                sram_addr <= awr(7 downto 0);

                -- CPU data selected
                din_sel <= '0';

                -- Perform cache write
                sram_wen <= '1';


                      
            -- CPU READ HIT
                      
            when HIT_READ_ADDR =>

                sram_addr <= awr(7 downto 0);


            when HIT_READ_WAIT =>

                sram_addr <= awr(7 downto 0);


                      
            -- DIRTY WRITE-BACK
                      
            when WB_BRAM_ADDR =>

                -- Cache SRAM:
                -- {Index, word counter}
                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                -- Main memory address uses OLD stored tag.
                sdram_addr <=
                    stored_tag
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd <= '1';


            when WB_BRAM_WAIT =>

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_addr <=
                    stored_tag
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd <= '1';


            when WB_MEM_PREP =>

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_addr <=
                    stored_tag
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd <= '1';


            when WB_MEM_STROBE =>

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_addr <=
                    stored_tag
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd   <= '1';

                -- One clock pulse
                sdram_memstrb <= '1';


                      
            -- BLOCK FILL
                      
            when FILL_MEM_PREP =>

                -- Requested NEW block uses AWR tag.
                sdram_addr <=
                    awr(15 downto 8)
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd <= '0';

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);


            when FILL_MEM_STROBE =>

                sdram_addr <=
                    awr(15 downto 8)
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd   <= '0';

                sdram_memstrb <= '1';

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);


            when FILL_BRAM_WRITE =>

                -- SDRAM data is selected as BlockRAM input
                din_sel <= '1';

                sram_addr <=
                    awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                -- Write byte into cache
                sram_wen <= '1';

                -- Keep SDRAM address stable
                sdram_addr <=
                    awr(15 downto 8)
                    & awr(7 downto 5)
                    & std_logic_vector(word_cnt);

                sdram_wr_rd <= '0';


        end case;

    end process;


end Behavioral;