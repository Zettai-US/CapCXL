load_package device

puts "FAMILIES_WITH_AGILEX:"
foreach family [get_family_list] {
    if {[string match -nocase "*Agilex*" $family]} {
        puts $family
    }
}

puts "AGIB_PARTS:"
foreach part [get_part_list] {
    if {[string match -nocase "*AGIB023*" $part] || [string match -nocase "*AGIB027*" $part]} {
        puts $part
    }
}

set target_part AGIB023R18A1E1V
puts "TARGET_PART_INFO:"
foreach opt {-family -family_variant -device -sip_tile -package -speed_grade -temperature_grade} {
    if {[catch {get_part_info $opt $target_part} value]} {
        puts "$opt=<error: $value>"
    } else {
        puts "$opt=$value"
    }
}
