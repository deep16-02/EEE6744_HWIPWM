# sim_top.do - batch simulation of the board top level TOP.v (opcode load button).
# Run from the sim_top\ folder (see scripts\run_top_sim.ps1):  vsim -c -do ../scripts/sim_top.do
# Uses tb\CLOCK_DIVIDER_SIM.v (fast stand-in) instead of rtl\CLOCK_DIVIDER.v.
transcript file ../results/top_sim_log.txt
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -work work +incdir+../rtl ../rtl/MIPS_CONTROLLER.v ../rtl/MIPS_CONTROLLER_WM.v ../rtl/MIPS_CONTROLLER_WM_OBF.v ../rtl/TOP.v ../tb/CLOCK_DIVIDER_SIM.v ../tb/tb_top.v
vsim -c -onfinish stop work.tb_top
run -all
quit -f
