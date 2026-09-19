# Inspect the existing fitted receive boundaries without changing the design.
load_package project
load_package sdc
if {[llength $quartus(args)] != 3} {error "usage: project revision fresh-output.tsv"}
lassign $quartus(args) project revision output
if {[file exists $output] || [file exists ${output}.registers.tsv]} {error "refusing to overwrite evidence"}
project_open $project -revision $revision
create_timing_netlist
# Connectivity does not need timing constraints. The historical fitted image
# predates the current snapshot SDC; do not apply new constraints to that image.
set fd [open $output w]
puts $fd "seed\tdirection\tendpoint"
set patterns [list \
    {*|u_rnr_cxl_ehp_wrapper|rx_st0_hvalid*} \
    {*|u_rnr_cxl_ehp_wrapper|rx_st0_dvalid*} \
    {*|u_rnr_cxl_ehp_wrapper|rx_st0_passthrough*} \
    {*|cxl_io_rx_multi_segment|*valid*} \
    {*|cxl_io_rx_multi_segment|*passthrough*} \
    {*|cxl_io_rx_multi_segment|*sop*} \
    {*|cxl_io_rx_multi_segment|*eop*} \
    {*|cxl_io_rx_avst_parser_inst0|*valid*} \
    {*|cxl_io_rx_avst_parser_inst0|*passthrough*} \
    {*|pdecode1|p_slcfgwr1} \
    {*|pdecode1|p_slcfgrd1}]
set seen [dict create]
foreach pattern $patterns {
    set regs [get_registers -nowarn $pattern]
    if {[get_collection_size $regs] == 0} {
        puts $fd "$pattern\tmissing_seed\tquery did not match"
    }
    foreach_in_collection reg $regs {
        set name [get_register_info -name $reg]
        if {[dict exists $seen $name]} {continue}
        dict set seen $name 1
        foreach direction {fanin fanout} {
            if {$direction eq "fanin"} {
                set nodes [get_fanins -synch $reg]
            } else {
                set nodes [get_fanouts $reg]
            }
            foreach_in_collection node $nodes {
                puts $fd "$name\t$direction\t[get_node_info -name $node]"
            }
        }
    }
}
close $fd
set fd [open ${output}.registers.tsv w]
puts $fd "physical_register\trtl_alias\tqualification"
foreach_in_collection reg [get_registers -nowarn {*|cxl_io_rx_avst_parser_multiseg_top|*}] {
    set name [get_register_info -name $reg]
    puts $fd "$name\t[regsub {~.*$} $name {}]\tconnectivity_only_clock_unqualified"
}
close $fd
puts "Inspected [dict size $seen] seeds; connectivity is not transaction proof."
delete_timing_netlist
project_close
