create_clock -name clk27M -period 37.037 [get_ports {clk27M}]
create_generated_clock -name clk_phy -source [get_ports {clk27M}] -multiply_by 25 -divide_by 9 [get_pins {cpuclk/pllvr_inst/CLKOUT}]
create_generated_clock -name clk_sys -source [get_pins {cpuclk/pllvr_inst/CLKOUT}] -divide_by 2 [get_nets {sys}]
