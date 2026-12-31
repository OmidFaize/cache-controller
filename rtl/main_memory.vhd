library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;



entity main_memory is
    Port (
        clk   : in  STD_LOGIC;

        en    : in  STD_LOGIC;
        we    : in  STD_LOGIC;

        addr  : in  STD_LOGIC_VECTOR(14 downto 0);

        din   : in  STD_LOGIC_VECTOR(7 downto 0);
        dout  : out STD_LOGIC_VECTOR(7 downto 0)
    );
end main_memory;


architecture Behavioral of main_memory is

     
    -- 32 KiB byte-addressable memory.
     
    type ram_type is array (0 to 32767)
        of STD_LOGIC_VECTOR(7 downto 0);

     
    -- Initialize Main Memory to zero.
     
    signal ram : ram_type :=
        (others => (others => '0'));

    signal dout_reg : STD_LOGIC_VECTOR(7 downto 0) :=
        (others => '0');


     
    -- Ask XST to implement this memory using Block RAM.
     
    attribute ram_style : string;
    attribute ram_style of ram : signal is "block";


begin

     
    -- Synchronous memory
     
    process(clk)
    begin

        if rising_edge(clk) then

            if en = '1' then

                if we = '1' then

                      
                    -- WRITE
                      
                    ram(to_integer(unsigned(addr))) <= din;

                else

                      
                    -- READ
                      
                    dout_reg <= ram(to_integer(unsigned(addr)));

                end if;

            end if;

        end if;

    end process;


    dout <= dout_reg;


end Behavioral;