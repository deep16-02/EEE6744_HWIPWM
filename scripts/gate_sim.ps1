# gate_sim.ps1 - write the one-hot build's netlist and simulate it against the RTL.
# Needs a compiled quartus\ctrl_wm_nostate_onehot (scripts\build.tcl ctrl_wm_nostate_onehot).
# Usage:  powershell -ExecutionPolicy Bypass -File scripts\gate_sim.ps1
. "$PSScriptRoot\env.ps1"

$proj = Join-Path $PROJ_ROOT "quartus\ctrl_wm_nostate_onehot"
Push-Location $proj
try {
    # Post-fit functional netlist (MAX 10 supports functional netlists only)
    & "$QUARTUS_BIN\quartus_eda.exe" ctrl_wm_nostate_onehot --simulation --tool=modelsim_oem --format=verilog |
        Select-String -Pattern "Error|successful"
}
finally { Pop-Location }

$simDir = Join-Path $PROJ_ROOT "sim_gate"
New-Item -ItemType Directory -Force $simDir | Out-Null
Push-Location $simDir
try {
    & $VSIM -c -do ../scripts/gate_sim.do | Select-String -Pattern "ERROR|Error|===|\(a\)|\(b\)|\(c\)|GATE|TOTAL|RESULT"
}
finally { Pop-Location }
