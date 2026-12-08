# gate_sim.do - gate-level check of the ONE-HOT re-encoded build (run from sim_gate\, see gate_sim.ps1)
# The post-fit netlist (WM_CTRL_NOSTATE, one-hot FSM) runs inside tb_equiv next to the RTL
# controllers and must match the RTL WM controller on every clock.
transcript file ../results/gate_sim_log.txt
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -work work +incdir+../rtl ../rtl/MIPS_CONTROLLER.v ../rtl/MIPS_CONTROLLER_WM.v ../rtl/MIPS_CONTROLLER_WM_OBF.v
vlog -work work ../quartus/ctrl_wm_nostate_onehot/simulation/questa/ctrl_wm_nostate_onehot.vo
vlog -work work +incdir+../rtl +define+GATE ../tb/tb_equiv.v
vsim -c -onfinish stop -L fiftyfivenm_ver -L altera_ver work.tb_equiv
run -all
quit -f
