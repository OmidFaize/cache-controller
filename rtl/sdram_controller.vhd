library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity sdram_controller is
    Port (
         
        -- Interface from Cache Controller
         
        addr       : in  STD_LOGIC_VECTOR(15 downto 0);
        wr_rd      : in  STD_LOGIC;
        memstrb    : in  STD_LOGIC;

        din        : in  STD_LOGIC_VECTOR(7 downto 0);
        dout       : out STD_LOGIC_VECTOR(7 downto 0);

         
        -- Interface to Main Memory
         
        mem_en     : out STD_LOGIC;
        mem_we     : out STD_LOGIC;

        mem_addr   : out STD_LOGIC_VECTOR(14 downto 0);

        mem_din    : out STD_LOGIC_VECTOR(7 downto 0);
        mem_dout   : in  STD_LOGIC_VECTOR(7 downto 0)
    );
end sdram_controller;


architecture Behavioral of sdram_controller is

begin

       
    -- MEMSTRB tells Main Memory to perform an operation.
       
    mem_en <= memstrb;


       
    -- WR/RD:
    -- 0 = read
    -- 1 = write
       
    mem_we <= wr_rd;


    mem_addr <= addr(14 downto 0);


       
    -- Cache -> Main Memory data
       
    mem_din <= din;


       
    -- Main Memory -> Cache data
       
    dout <= mem_dout;


end Behavioral;