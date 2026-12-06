create_clock -name virtual_clk -period 10.0
set_input_delay 0.0 -clock virtual_clk [all_inputs]
set_input_transition 0.1 [all_inputs]
set_output_delay 0.0 -clock virtual_clk [all_outputs]
set_load 0.01 [all_outputs]
