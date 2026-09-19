load_package report
if {[llength $quartus(args)] != 2} {error "usage: project revision"}
lassign $quartus(args) project revision
project_open $project -revision $revision
load_report
foreach panel [get_report_panel_names] {
    puts "PANEL_NAME: $panel"
    if {[regexp -nocase {signal.?tap|in-system|debug|unmatched|ignored} $panel]} {
        puts "PANEL: $panel"
        set id [get_report_panel_id $panel]
        set rows [get_number_of_rows -id $id]
        for {set row 0} {$row < $rows} {incr row} {
            puts [join [get_report_panel_row -id $id -row $row] "\t"]
        }
    }
}
unload_report
project_close
