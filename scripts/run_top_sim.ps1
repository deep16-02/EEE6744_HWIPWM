# run_top_sim.ps1 - simulate TOP.v (opcode load button) and decode its LED dump.
# Usage:  powershell -ExecutionPolicy Bypass -File scripts\run_top_sim.ps1
# Log: results\top_sim_log.txt; LED pairs: results\top_sim_dump.txt
. "$PSScriptRoot\env.ps1"

$simDir = Join-Path $PROJ_ROOT "sim_top"		# separate work library for this testbench
New-Item -ItemType Directory -Force $simDir | Out-Null
Push-Location $simDir
try {
    & $VSIM -c -do ../scripts/sim_top.do | Select-String -Pattern "ERROR|Error|===|^# \(\d\)|presses|TOTAL|RESULT"
    Write-Host "`n--- Decoding the TOP LED dump with signature.py ---"
    & $PYTHON "$PROJ_ROOT\scripts\signature.py" --decode-file "$PROJ_ROOT\results\top_sim_dump.txt"
}
finally { Pop-Location }
