package require -exact qsys 25.1

set inst intel_rtile_cxl_top_0
foreach p {
    CXL_LANE_WIDTH
    DESIGN_TYPE
    MC_CHANNEL
    NUM_OF_SLICES
    CXL_IO_CHWIDTH
    CXL_IO_DWIDTH
    CXL_IO_PWIDTH
    HDMDECHDR_EN
    HDM_SIZE
    T1IP_ENABLE
    PF0_DEVICE_ID
    PF1_DEVICE_ID
} {
    if {[catch {get_instance_parameter_value $inst $p} value]} {
        puts "ERR $p $value"
    } else {
        puts "$p=$value"
    }
}

puts "PARAMETER_COMMANDS=[lsort [info commands *parameter*]]"

foreach p {CXL_LANE_WIDTH DESIGN_TYPE MC_CHANNEL NUM_OF_SLICES} {
    puts "PROPERTIES $p:"
    if {[catch {get_instance_parameter_values $inst $p} values]} {
        puts "  values_error=$values"
    } else {
        puts "  values=$values"
    }
    foreach prop {
        DEFAULT_VALUE
        DISPLAY_NAME
        DESCRIPTION
        TYPE
        UNITS
        ALLOWED_RANGES
        GROUP
        VISIBLE
        ENABLED
        HDL_PARAMETER
    } {
        if {[catch {get_instance_parameter_property $inst $p $prop} prop_value]} {
            puts "  $prop=<error: $prop_value>"
        } else {
            puts "  $prop=$prop_value"
        }
    }
}
