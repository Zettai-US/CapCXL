load_package jtag
foreach cable [get_hardware_names] {
    puts "Cable: $cable"
    puts "Devices: [get_device_names -hardware_name $cable]"
}
