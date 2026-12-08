# env.ps1 - tool paths for the EEE6744 HW IP watermarking project (portable).
# Dot-source it:   . .\scripts\env.ps1
# The project root is the folder above scripts\, wherever the project was copied.
# Tools are auto-detected. To force a path, set it before dot-sourcing, e.g.
#   $env:QUARTUS_BIN = "D:\intelFPGA_lite\23.1std\quartus\bin64"
#   $env:MODELSIM_BIN = "D:\intelFPGA\20.1\modelsim_ase\win32aloem"
#   $env:PYTHON_EXE = "C:\Python311\python.exe"

$PROJ_ROOT = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

# Return the first existing folder that contains the given exe
function Find-ToolDir([string]$override, [string[]]$patterns, [string]$exe) {
    if ($override -and (Test-Path (Join-Path $override $exe))) { return $override }
    foreach ($p in $patterns) {
        # Expand the wildcard folders first (Get-ChildItem -Filter ignores mid-path wildcards in PS 5.1)
        foreach ($d in (Resolve-Path -Path $p -ErrorAction SilentlyContinue)) {
            if (Test-Path (Join-Path $d.Path $exe)) { return $d.Path }
        }
    }
    return $null
}

# Quartus Prime Lite (MAX 10). Original machine: C:\altera_lite\25.1std\quartus\bin64
$QUARTUS_BIN = Find-ToolDir $env:QUARTUS_BIN @(
    "C:\altera_lite\25.1std\quartus\bin64",
    "C:\altera_lite\*\quartus\bin64",
    "C:\intelFPGA_lite\*\quartus\bin64",
    "C:\intelFPGA\*\quartus\bin64",
    "C:\altera\*\quartus\bin64") "quartus_sh.exe"

# ModelSim - Intel FPGA Starter Edition. Original machine: C:\intelFPGA\20.1\modelsim_ase\win32aloem
$MODELSIM_BIN = Find-ToolDir $env:MODELSIM_BIN @(
    "C:\intelFPGA\20.1\modelsim_ase\win32aloem",
    "C:\intelFPGA\*\modelsim_ase\win32aloem",
    "C:\intelFPGA_lite\*\modelsim_ase\win32aloem",
    "C:\intelFPGA_pro\*\modelsim_ase\win32aloem") "vsim.exe"

$QUARTUS_SH  = "$QUARTUS_BIN\quartus_sh.exe"
$QUARTUS_MAP = "$QUARTUS_BIN\quartus_map.exe"
$QUARTUS_FIT = "$QUARTUS_BIN\quartus_fit.exe"
$QUARTUS_STA = "$QUARTUS_BIN\quartus_sta.exe"
$QUARTUS_PGM = "$QUARTUS_BIN\quartus_pgm.exe"
$VLIB = "$MODELSIM_BIN\vlib.exe"
$VLOG = "$MODELSIM_BIN\vlog.exe"
$VSIM = "$MODELSIM_BIN\vsim.exe"

# Python 3 (for scripts\signature.py)
# The WindowsApps "python.exe" is only a Microsoft Store stub, so it is skipped.
if ($env:PYTHON_EXE) { $PYTHON = $env:PYTHON_EXE }
else {
    $PYTHON = Get-Command python, python3, py, python3.* -All -ErrorAction SilentlyContinue |
              Where-Object { $_.Source -notmatch '\\WindowsApps\\' } |
              Select-Object -First 1 -ExpandProperty Source
}

# Report what was found
if (-not $QUARTUS_BIN)  { Write-Warning "Quartus not found - set `$env:QUARTUS_BIN to the quartus\bin64 folder" }
if (-not $MODELSIM_BIN) { Write-Warning "ModelSim not found - set `$env:MODELSIM_BIN to the modelsim_ase\win32aloem folder" }
if (-not $PYTHON)       { Write-Warning "Python not found - install Python 3 or set `$env:PYTHON_EXE" }
