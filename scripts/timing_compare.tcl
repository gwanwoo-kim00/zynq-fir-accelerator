# Places and routes each filter alone at 100 MHz and compares the timing.
# vivado -mode batch -source scripts/timing_compare.tcl
set here   [file dirname [file normalize [info script]]]
set part   xc7z020clg400-2
set period 10.000
set result "Place and route result, $part, target 100 MHz\n"
append result [format "%-10s %10s %10s %8s %10s %5s %5s %5s\n" module WNS(ns) TNS(ns) failing Fmax(MHz) LUT FF DSP]

set f [open "$here/clock.xdc" w]
puts $f "create_clock -period $period -name clk \[get_ports clk\]"
close $f

foreach top {fir8 fir8_pipe fir8_last} {
    puts "==== $top ===="
    create_project -in_memory -part $part
    set src [glob -nocomplain "$here/../rtl/$top.v" "$here/../rtl/steps/$top.v"]
    read_verilog $src
    read_xdc     "$here/clock.xdc"
    synth_design -top $top -part $part -mode out_of_context
    opt_design
    place_design
    route_design

    report_timing_summary -file "$here/${top}_timing.txt"
    report_timing -max_paths 1 -file "$here/${top}_worst_path.txt"
    report_utilization -file "$here/${top}_util.txt"

    set wns  [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
    set bad  [get_timing_paths -max_paths 10000 -nworst 1 -setup -slack_lesser_than 0]
    set tns  0.0
    foreach p $bad { set tns [expr {$tns + [get_property SLACK $p]}] }
    set fmax [expr {1000.0 / ($period - $wns)}]
    set lut  [llength [get_cells -quiet -hierarchical -filter {REF_NAME =~ LUT*}]]
    set ff   [llength [get_cells -quiet -hierarchical -filter {REF_NAME =~ FD*}]]
    set dsp  [llength [get_cells -quiet -hierarchical -filter {REF_NAME =~ DSP48*}]]
    append result [format "%-10s %10.3f %10.3f %8d %10.1f %5d %5d %5d\n" \
        $top $wns $tns [llength $bad] $fmax $lut $ff $dsp]
    close_project
}

set f [open "$here/timing_result.txt" w]
puts $f $result
close $f
puts "\n$result"
puts "DONE: saved to timing_result.txt"
