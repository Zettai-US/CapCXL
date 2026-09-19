load_package names
if {[llength $quartus(args)] != 3} {error "usage: project revision output.tsv"}
lassign $quartus(args) project revision output
project_open $project -revision $revision
set fd [open $output w]
puts $fd "node\tnode_type\tobservable_type"
set seen [dict create]
foreach mode {pre_synthesis stp_pre_synthesis} {
foreach pattern {*cam*clk* *sbr*clk* *coreclkout* *avmm_clk *trace_cfg_detail* *u_cfg_detail*} {
    foreach_in_collection id [get_names -filter $pattern -observable_type $mode] {
        set name [get_name_info -info full_path -observable_type $mode $id]
        if {[dict exists $seen $name]} {continue}
        dict set seen $name 1
        puts $fd "$name\t[get_name_info -info node_type -observable_type $mode $id]\t$mode"
    }
}
}
close $fd
puts "Pre-synthesis debug candidates: [dict size $seen]"
project_close
