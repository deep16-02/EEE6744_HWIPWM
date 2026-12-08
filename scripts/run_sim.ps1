# run_sim.ps1 - run the batch equivalence simulation and decode the dumped signature.
# Usage (from anywhere):  powershell -ExecutionPolicy Bypass -File scripts\run_sim.ps1
. "$PSScriptRoot\env.ps1"

$simDir = Join-Path $PROJ_ROOT "sim"			# ModelSim work library lives here
New-Item -ItemType Directory -Force $simDir | Out-Null
Push-Location $simDir
try {
    & $PYTHON "$PROJ_ROOT\scripts\signature.py" --write-vh	# make sure the .vh files are current
    & $VSIM -c -do ../scripts/sim.do | Select-String -Pattern "ERROR|Error|Warning|===|WM_SIG|\(a\)|\(b\)|\(c\)|TOTAL|RESULT"
    Write-Host "`n--- Decoding the simulated ALUOp dump with signature.py ---"
    & $PYTHON "$PROJ_ROOT\scripts\signature.py" --decode-file "$PROJ_ROOT\results\sim_dump.txt"
}
finally {
    Pop-Location
}
