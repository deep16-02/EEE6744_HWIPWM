# build.tcl - create and compile all Quartus projects, then collect resources and Fmax.
#
# Run from the project root:
#   C:\altera_lite\25.1std\quartus\bin64\quartus_sh.exe -t scripts/build.tcl            (all builds)
#   C:\altera_lite\25.1std\quartus\bin64\quartus_sh.exe -t scripts/build.tcl top_wm     (some builds)
#
# Each build gets its own project folder quartus/<build>/. Results go to
# results/table.csv and results/table.md (rows for builds that were not compiled are read
# from their existing reports, if any).

package require ::quartus::project
package require ::quartus::flow

# ------------------------------------------------------------------------------------------
# Settings you may need to change
# ------------------------------------------------------------------------------------------
set PART  "10M50SAE144C8G"     ;# MAX 10 on the HaHa 3X board (board/HAHA3X_PINS.md)
set IOSTD "3.3-V LVTTL"

set ROOT [file normalize [file join [file dirname [info script]] ..]]
set RTL  "$ROOT/rtl"

# HaHa 3X pin assignments (board/HAHA3X_PINS.md, from the course pin file
# board/haha3x_course_pins.qsf). The old ref/TOP.v numbers were GOWIN HaHa V3.0 pins.
set PINS {
    CLK_50 PIN_26
    SW[0]  PIN_97
    SW[1]  PIN_96
    SW[2]  PIN_93
    SW[3]  PIN_92
    SW[4]  PIN_91
    SW[5]  PIN_90
    SW[6]  PIN_89
    SW[7]  PIN_87
    LED[0] PIN_110
    LED[1] PIN_106
    BTN1   PIN_84
}
# BTN1 = push button btn[1] on the 3X (reads HIGH when pressed): "load opcode" in rtl/TOP.v
# USE_PINS = 1: TOP builds get the real HaHa 3X pins above (safe to program onto the board).
set USE_PINS 1

# 7-segment display: SEG[6:0] = G..A, SEG[7] = DP, active high
set SEG_PINS {
    SEG[0] PIN_123
    SEG[1] PIN_119
    SEG[2] PIN_117
    SEG[3] PIN_116
    SEG[4] PIN_118
    SEG[5] PIN_120
    SEG[6] PIN_126
    SEG[7] PIN_111
}

# Builds: name  top-level  WM-parameter (- = none)  state-machine encoding  source files
set BUILDS {
    ctrl_orig       MIPS_CONTROLLER        -  USER-ENCODED  {MIPS_CONTROLLER.v}
    ctrl_wm         MIPS_CONTROLLER_WM     -  USER-ENCODED  {MIPS_CONTROLLER_WM.v}
    ctrl_obf        MIPS_CONTROLLER_WM_OBF -  USER-ENCODED  {MIPS_CONTROLLER_WM_OBF.v}
    ctrl_wm_onehot  MIPS_CONTROLLER_WM     -  ONE-HOT       {MIPS_CONTROLLER_WM.v}
    ctrl_wm_nostate         WM_CTRL_NOSTATE -  USER-ENCODED  {WM_CTRL_NOSTATE.v MIPS_CONTROLLER_WM.v}
    ctrl_wm_nostate_onehot  WM_CTRL_NOSTATE -  ONE-HOT       {WM_CTRL_NOSTATE.v MIPS_CONTROLLER_WM.v}
    top_orig        TOP                    0  USER-ENCODED  {TOP.v CLOCK_DIVIDER.v MIPS_CONTROLLER.v MIPS_CONTROLLER_WM.v MIPS_CONTROLLER_WM_OBF.v}
    top_wm          TOP                    1  USER-ENCODED  {TOP.v CLOCK_DIVIDER.v MIPS_CONTROLLER.v MIPS_CONTROLLER_WM.v MIPS_CONTROLLER_WM_OBF.v}
    top_obf         TOP                    2  USER-ENCODED  {TOP.v CLOCK_DIVIDER.v MIPS_CONTROLLER.v MIPS_CONTROLLER_WM.v MIPS_CONTROLLER_WM_OBF.v}
    top_wm_onehot   TOP                    1  ONE-HOT       {TOP.v CLOCK_DIVIDER.v MIPS_CONTROLLER.v MIPS_CONTROLLER_WM.v MIPS_CONTROLLER_WM_OBF.v}
}

# Extra build, compiled ONLY when named (scripts\build.ps1 top_wm_stp) and NOT in the results
# table: top_wm + the Signal Tap logic analyzer from signaltap/stp1.stp (if that file exists).
# Kept separate so the analyzer's logic never changes the resource/timing numbers of top_wm.
set EXTRA_BUILDS {
    top_wm_stp      TOP                    1  USER-ENCODED  {TOP.v CLOCK_DIVIDER.v MIPS_CONTROLLER.v MIPS_CONTROLLER_WM.v MIPS_CONTROLLER_WM_OBF.v}
}
set STP_FILE "$ROOT/signaltap/stp1.stp"	;# made in the Signal Tap GUI

# ------------------------------------------------------------------------------------------
# Create one project and compile it
# ------------------------------------------------------------------------------------------
proc build_one {name top wm enc files} {
    global ROOT RTL PART IOSTD PINS SEG_PINS USE_PINS STP_FILE
    set dir "$ROOT/quartus/$name"
    file mkdir $dir
    cd $dir

    project_new $name -overwrite
    set_global_assignment -name FAMILY "MAX 10"
    set_global_assignment -name DEVICE $PART
    set_global_assignment -name TOP_LEVEL_ENTITY $top
    set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
    set_global_assignment -name SEARCH_PATH $RTL                 ;# for `include "wm_sig.vh"
    foreach f $files { set_global_assignment -name VERILOG_FILE "$RTL/$f" }

    # Wrapper test builds: remove the state port so Quartus can extract/re-encode the FSM
    if {$top eq "WM_CTRL_NOSTATE"} {
        set_global_assignment -name VERILOG_MACRO "WM_NO_STATE_PORT=1"
    }

    # Keep the RTL state codes in hardware (or force one-hot for the re-encoding test)
    set_global_assignment -name STATE_MACHINE_PROCESSING $enc

    set_global_assignment -name STRATIX_DEVICE_IO_STANDARD $IOSTD
    set_global_assignment -name RESERVE_ALL_UNUSED_PINS_WEAK_PULLUP "AS INPUT TRI-STATED"

    if {$top eq "TOP"} {
        set_parameter -name WM $wm
        set_global_assignment -name SDC_FILE "$ROOT/scripts/top.sdc"
        if {$USE_PINS} {
            foreach {sig pin} [concat $PINS $SEG_PINS] {
                set_location_assignment $pin -to $sig
                set_instance_assignment -name IO_STANDARD $IOSTD -to $sig
            }
        }
    } else {
        set_global_assignment -name SDC_FILE "$ROOT/scripts/ctrl.sdc"
    }

    # Signal Tap build only: add the logic analyzer if the .stp has been created
    if {$name eq "top_wm_stp" && [file exists $STP_FILE]} {
        set_global_assignment -name ENABLE_SIGNALTAP ON
        set_global_assignment -name USE_SIGNALTAP_FILE $STP_FILE
        set_global_assignment -name SIGNALTAP_FILE $STP_FILE
        puts "Signal Tap enabled: $STP_FILE"
    }
    export_assignments

    puts "=== Compiling $name ($top, WM=$wm, $enc, $PART) ==="
    if {$name eq "top_wm_stp" && [file exists $STP_FILE]} {
        # Signal Tap must be registered by quartus_stp before synthesis, so this build closes
        # the project, runs quartus_stp --enable, then compiles with quartus_sh --flow.
        project_close
        set bin $::quartus(binpath)
        if {[catch {exec [file join $bin quartus_stp] $name --stp_file $STP_FILE --enable} m]} { puts $m }
        if {[catch {exec [file join $bin quartus_sh] --flow compile $name} m]} {
            puts "COMPILE FAILED for $name"
        } else {
            puts "Info (293000): Quartus Prime Full Compilation was successful (with Signal Tap)"
        }
        cd $ROOT
        return
    }
    if {[catch {execute_flow -compile} err]} {
        puts "COMPILE FAILED for $name: $err"
    }
    project_close
    cd $ROOT
}

# ------------------------------------------------------------------------------------------
# Report parsing (plain text reports in quartus/<build>/output_files/)
# ------------------------------------------------------------------------------------------
proc read_file {path} {
    if {![file exists $path]} { return "" }
    set fh [open $path r]; set txt [read $fh]; close $fh
    return $txt
}

# "Total logic elements : 31 / 8,064 ( < 1 % )"  ->  31
proc fit_value {txt key} {
    if {[regexp "$key\\s*:\\s*(\[0-9,\]+)" $txt -> v]} { return [string map {, ""} $v] }
    return "n/a"
}

# Restricted Fmax per clock from the "Slow 1200mV 85C Model Fmax Summary" panel
proc fmax_list {sta} {
    set result {}
    set start [string first "; Slow 1200mV 85C Model Fmax Summary" $sta]   ;# the panel, not the table of contents
    if {$start < 0} { return $result }
    foreach line [lrange [split [string range $sta $start end] "\n"] 1 20] {
        # ; 254.07 MHz ; 250.0 MHz ; clk ; note ;
        if {[regexp {^;\s*([0-9.]+) MHz\s*;\s*([0-9.]+) MHz\s*;\s*(\S+)\s*;} $line -> fmax rfmax clk]} {
            lappend result $clk $rfmax
        } elseif {[llength $result] > 0 && [string match "+*" $line]} {
            break
        }
    }
    return $result
}

# Number of state machines Quartus extracted, and the register width of the first one
proc fsm_info {map} {
    set n [regexp -all {; State Machine - \|} $map]
    return $n
}

proc collect {} {
    global ROOT BUILDS PART
    file mkdir "$ROOT/results"
    set rows {}
    foreach {name top wm enc files} $BUILDS {
        set out "$ROOT/quartus/$name/output_files"
        set fit [read_file "$out/$name.fit.summary"]
        set sta [read_file "$out/$name.sta.rpt"]
        set map [read_file "$out/$name.map.rpt"]
        if {$fit eq ""} { continue }
        set le   [fit_value $fit "Total logic elements"]
        set comb [fit_value $fit "Total combinational functions"]
        set regs [fit_value $fit "Dedicated logic registers"]
        set pins [fit_value $fit "Total pins"]
        set fm [fmax_list $sta]
        set f_main "n/a"; set f_slow "n/a"
        foreach {clk f} $fm {
            if {$clk eq "clk" || $clk eq "CLK_50"} { set f_main $f }
            if {$clk eq "clk_slow"} { set f_slow $f }
        }
        set fsms [fsm_info $map]
        lappend rows [list $name $top $wm $enc $le $comb $regs $pins $fsms $f_main $f_slow]
    }

    set csv [open "$ROOT/results/table.csv" w]
    puts $csv "build,top,WM,encoding,logic_elements,comb_functions,registers,pins,fsm_extracted,fmax_mhz_clk_or_CLK_50,fmax_mhz_clk_slow"
    foreach r $rows { puts $csv [join $r ","] }
    close $csv

    set md [open "$ROOT/results/table.md" w]
    puts $md "# Resource and timing results ($PART, Quartus Prime Lite 25.1std)"
    puts $md ""
    puts $md "Fmax = restricted Fmax, Slow 1200mV 85C model. Controller-only builds: clock \"clk\"."
    puts $md "TOP builds: CLK_50 (clock divider) and clk_slow (controller, divided clock)."
    puts $md ""
    puts $md "| Build | Top | WM | Encoding | Logic elements | Comb. functions | Registers | Pins | FSMs extracted | Fmax clk / CLK_50 (MHz) | Fmax clk_slow (MHz) |"
    puts $md "|---|---|---|---|---|---|---|---|---|---|---|"
    foreach r $rows { puts $md "| [join $r { | }] |" }
    close $md
    puts "Wrote results/table.csv and results/table.md"
}

# ------------------------------------------------------------------------------------------
# Main
# ------------------------------------------------------------------------------------------
set wanted $quartus(args)
foreach {name top wm enc files} $BUILDS {
    if {[llength $wanted] == 0 || [lsearch -exact $wanted $name] >= 0} {
        build_one $name $top $wm $enc $files
    }
}
foreach {name top wm enc files} $EXTRA_BUILDS {
    if {[lsearch -exact $wanted $name] >= 0} {
        build_one $name $top $wm $enc $files
    }
}
collect
