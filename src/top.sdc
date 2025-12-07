create_clock -name clk27 -period 37.037 [get_ports {clk_27}]
# Optional: declare rst_n as async reset later if you add it.
# set_false_path -from [get_ports rst_n]
