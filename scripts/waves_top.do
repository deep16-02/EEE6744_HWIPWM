# waves_top.do - open the board-top testbench (tb_top) in the ModelSim GUI for screenshots.
# Shows the opcode load button, the hand-over to the slow clock, the trigger and the dump.
# From the project root:  cd sim_top;  & $VSIM -do ../scripts/waves_top.do
# (Uses tb\CLOCK_DIVIDER_SIM.v: one slow clock = 10.2 us in simulation instead of 2.7 s.)
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -work work +incdir+../rtl ../rtl/MIPS_CONTROLLER.v ../rtl/MIPS_CONTROLLER_WM.v ../rtl/MIPS_CONTROLLER_WM_OBF.v ../rtl/TOP.v ../tb/CLOCK_DIVIDER_SIM.v ../tb/tb_top.v
vsim -voptargs=+acc -onfinish stop work.tb_top

add wave -divider "Board inputs"
add wave -label S0_reset            /tb_top/SW(0)
add wave -label "S7..S2 switches" -radix binary /tb_top/SW(7:2)
add wave -label BTN1                /tb_top/BTN1
add wave -divider "Opcode load register (TOP.v)"
add wave -label load_pulse          /tb_top/dut/load_pulse
add wave -label op_load  -radix binary /tb_top/dut/op_load
add wave -label "Opcode to controller" -radix binary /tb_top/dut/Opcode
add wave -divider "Watermarked controller"
add wave -label slow_clock          /tb_top/dut/clk_out
add wave -label state    -radix hex /tb_top/dut/state
add wave -label dump_cnt -radix unsigned /tb_top/dut/g_ctrl/myMIPS_CONTROLLER/dump_cnt
add wave -label "LED1 LED0 (ALUOp)" -radix binary /tb_top/LED
add wave -divider "Original controller (same inputs)"
add wave -label orig_state -radix hex /tb_top/orig/state

run -all
wave zoom full
