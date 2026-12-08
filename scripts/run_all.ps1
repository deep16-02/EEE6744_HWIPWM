# run_all.ps1 - reproduce all work so far in one go:
#   1) RTL equivalence simulation (ModelSim)    -> results\sim_log.txt, results\sim_dump.txt
#   2) all Quartus builds + results table        -> results\table.md / table.csv
#   3) gate-level sim of the one-hot netlist     -> results\gate_sim_log.txt
# Usage:  powershell -ExecutionPolicy Bypass -File scripts\run_all.ps1
Write-Host "===== 1/3 RTL simulation ====="
& "$PSScriptRoot\run_sim.ps1"
Write-Host "`n===== 1b/3 TOP simulation (opcode load button) ====="
& "$PSScriptRoot\run_top_sim.ps1"
Write-Host "`n===== 2/3 Quartus builds (takes several minutes) ====="
& "$PSScriptRoot\build.ps1"
Write-Host "`n===== 3/3 Gate-level simulation of the one-hot build ====="
& "$PSScriptRoot\gate_sim.ps1"
