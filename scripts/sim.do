# sim.do - batch equivalence simulation (run from the sim\ folder, see scripts\run_sim.ps1)
#   vsim -c -do ../scripts/sim.do
# Prints RESULT: PASS / FAIL and writes ../results/sim_dump.txt and ../results/sim_log.txt

transcript file ../results/sim_log.txt
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -work work +incdir+../rtl ../rtl/MIPS_CONTROLLER.v ../rtl/MIPS_CONTROLLER_WM.v ../rtl/MIPS_CONTROLLER_WM_OBF.v ../tb/tb_equiv.v
vsim -c -onfinish stop work.tb_equiv
run -all
quit -f
