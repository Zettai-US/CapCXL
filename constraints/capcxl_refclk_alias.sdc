# The imported cxl_t3_2slice SDC was generated for a top-level wrapper whose
# clock ports were named refclk0/refclk1. The IA-780I board top names the same
# pins PCIE_REFCLK0/PCIE_REFCLK1, so add matching clock names here.

if {[llength [get_ports -nowarn {PCIE_REFCLK0}]] && ![llength [get_clocks -nowarn {refclk0}]]} {
    create_clock -name refclk0 -period 10.000 [get_ports -nowarn {PCIE_REFCLK0}]
}

if {[llength [get_ports -nowarn {PCIE_REFCLK1}]] && ![llength [get_clocks -nowarn {refclk1}]]} {
    create_clock -name refclk1 -period 10.000 [get_ports -nowarn {PCIE_REFCLK1}]
}

if {[llength [get_ports -nowarn {USER_CLK}]] && ![llength [get_clocks -nowarn {capcxl_user_clk}]]} {
    create_clock -name capcxl_user_clk -period 10.000 [get_ports -nowarn {USER_CLK}]
}
