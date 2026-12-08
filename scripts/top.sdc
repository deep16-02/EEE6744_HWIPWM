# top.sdc - timing constraints for the full TOP builds
# 50 MHz board clock on PIN_26 (HaHa 3X)
create_clock -name CLK_50 -period 20.000 [get_ports CLK_50]

# Slow controller clock made by CLOCK_DIVIDER (real period about 2.7 s). That period is outside
# the range the Timing Analyzer accepts (max about 2.1 ms), so a create_generated_clock with
# -divide_by 134217726 is ignored. Instead it is declared as its own clock with a nominal
# 20 ns period: the Fmax report then measures the controller logic itself.
create_clock -name clk_slow -period 20.000 [get_registers {*myCLOCK_DIVIDER|clkout}]

# The two clocks are not related in a timing sense (the divider output is a ripple clock)
set_clock_groups -asynchronous -group {CLK_50} -group {clk_slow}

derive_clock_uncertainty

# Switches, LEDs and the 7-segment display are slow human I/O: no I/O timing requirement
set_false_path -from [get_ports {SW[*]}]
set_false_path -from [get_ports {BTN1}]
# The opcode hand-over op_ctrl (CLK_50) -> controller (clk_slow) is in the asynchronous groups
# above, so it is not timed here. It is safe by construction: op_ctrl only changes while the
# slow clock is high, >= 20 ns after its rising edge and ~1.34 s before the next (see TOP.v).
set_false_path -to   [get_ports {LED[*] SEG[*]}]
