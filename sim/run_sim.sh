#!/bin/sh
# RTL simulation of project1_top with GHDL (VHDL-2008). Run from this folder.
set -e
RTL=../rtl
ghdl -a --std=08 -fsynopsys sim_support.vhd $RTL/CPU_gen.vhd $RTL/cache_controller.vhd \
     $RTL/sdram_controller.vhd $RTL/main_memory.vhd $RTL/project1_top.vhd tb_project1.vhd
ghdl -e --std=08 -fsynopsys tb_project1
ghdl -r --std=08 -fsynopsys tb_project1 --ieee-asserts=disable "$@"
