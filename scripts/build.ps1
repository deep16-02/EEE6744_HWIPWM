# build.ps1 - run scripts\build.tcl with Quartus from the project root.
# Usage:  powershell -ExecutionPolicy Bypass -File scripts\build.ps1                 (all 10 builds)
#         powershell -ExecutionPolicy Bypass -File scripts\build.ps1 ctrl_wm top_wm  (some builds)
. "$PSScriptRoot\env.ps1"
Push-Location $PROJ_ROOT
try {
    & $QUARTUS_SH -t scripts/build.tcl @args |
        Select-String -Pattern "^Error|COMPILE FAILED|=== Compiling|Full Compilation was|Wrote"
    Get-Content "$PROJ_ROOT\results\table.md"
}
finally { Pop-Location }
