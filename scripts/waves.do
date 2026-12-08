# waves.do - open the directed demo in the ModelSim GUI for screenshots.
# From the project root:  cd sim;  & $VSIM -do ../scripts/waves.do
if {![file exists work]} { vlib work }
vlog -work work +incdir+../rtl ../rtl/MIPS_CONTROLLER_WM.v ../tb/tb_demo.v
vsim -voptargs=+acc work.tb_demo

add wave -divider Inputs
add wave -label clk          /tb_demo/clk
add wave -label reset        /tb_demo/reset
add wave -label Opcode -radix binary /tb_demo/Opcode
add wave -divider FSM
add wave -label state  -radix hex    /tb_demo/state
add wave -label dump_cnt -radix unsigned /tb_demo/dut/dump_cnt
add wave -divider Outputs
add wave -label ALUOp  -radix binary /tb_demo/ALUOp
add wave -label MemRead  /tb_demo/MemRead
add wave -label MemWrite /tb_demo/MemWrite
add wave -label RegWrite /tb_demo/RegWrite
add wave -label PCSel    /tb_demo/PCSel

run -all
wave zoom full
