# (C) 2001-2025 Altera Corporation. All rights reserved.
# Your use of Altera Corporation's design tools, logic functions and other 
# software and tools, and its AMPP partner logic functions, and any output 
# files from any of the foregoing (including device programming or simulation 
# files), and any associated documentation or information are expressly subject 
# to the terms and conditions of the Altera Program License Subscription 
# Agreement, Altera IP License Agreement, or other applicable 
# license agreement, including, without limitation, that your use is for the 
# sole purpose of programming logic devices manufactured by Altera and sold by 
# Altera or its authorized distributors.  Please refer to the applicable 
# agreement for further details.
export LD_LIBRARY_PATH=/usr/synopsys/vc_static-O-2018.09-SP2-2/vcs-mx/linux64//lib/
export QUARTUS_ROOTDIR=~/opt/unionfs/alt_25_1/quartus/
export UVM_HOME=/usr/synopsys/vc_static-O-2018.09-SP2-2/vcs-mx/etc/uvm-1.2/
export TBDIR=/nfs/prj/cxl_mem_expansion/cxl_mem_expansion_0.3.1/source/rtl/cocotb/
export AVERY_PCIE=/nfs/vip/apciexactor-2.5b.h1.cxl/  
export ASIM_DIR=../../../../sim/

# dict set design_files "chai_nvm.sv"
#sed -i -e 's/ dict set design_files \"chai_nvm.sv\"/#dict set design_files \"chai_nvm.sv\"/g' ../../../../ip/pcie_ed_sim/pcie_ed_sim_chai_nvm_0/sim/common/vcs_files.tcl

sh $ASIM_DIR/vcs_setup.sh \
	USER_DEFINED_COMPILE_OPTIONS="" USER_DEFINED_SIM_OPTIONS="" USER_DEFINED_ELAB_OPTIONS="+define+RTILE_OVERCLK_FASTSIM\ +define+RTILE_PCIE_TOP_EQ_BYPASS_FASTSIM\ +define+RTILE_PCIE_TOP_EQ_BYPASS_FASTSIM_H2H\ +define+RTILE_FASTSIM_FORCE_PLL_LOCK_TIME\ +define+RTILE_FASTSIM\ +define+XTOR_PCIECXL_LM_SVS_SERDES_ARCHITECTURE\ +define+RTILE_PIPE_MODE\ +define+RNR_FASTSIM_AIB_BYPASS" USER_DEFINED_SIM_OPTIONS="" DEVICES_SIM_LIB_DIR=$QUARTUS_ROOTDIR/../devices/sim_lib2   QUARTUS_SIM_LIB_DIR=$QUARTUS_ROOTDIR/eda/sim_lib2 \
	TOP_LEVEL_NAME="apci_top+mem2nvme_test"
