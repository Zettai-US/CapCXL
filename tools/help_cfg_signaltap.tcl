load_package stp
puts "Session commands: [info commands *session*]"
puts "STP commands: [info commands ::quartus::stp::*]"
foreach command {open_session close_session run run_multiple_start run_multiple_end stop export_data_log} {
    puts "=== $command ==="
    catch {$command -long_help} message
    puts $message
}
