//---------------------------------
// Common files
//---------------------------------
+incdir+$UVM_HOME/src
+incdir+$UVM_HOME/src/vcs
+incdir+$UVM_HOME/verdi
$UVM_HOME/src/uvm_pkg.sv  
$UVM_HOME/src/vcs/uvm_custom_install_vcs_recorder.sv
$UVM_HOME/verdi/uvm_custom_install_verdi_recorder.sv

//---------------------------------
// AVERY BFM files
//---------------------------------
+define+AVERY_VCS 
-sverilog 
//$AVERY_PLI/lib.linux/libtb_vcs64.a 
//-P $AVERY_PLI/tb_vcs64.tab   
-CFLAGS 
-DVCS 
//+define+AVERY_UVM 
+define+UVM_NO_DEPRECATED 
+define+APCI_UVM_NO_START_BFM
+define+AVERY_NAMED_CONSTRUCTOR
//+define+AVERY_CXL
//+define+APCI_NEW_PHY 
//+define+APCI_TOP_PATH=$TOP_MODULE

+incdir+$AVERY_PCIE/src.uvm 
+incdir+$UVM_HOME/src 
+incdir+$AVERY_PCIE/testsuite/examples.uvm 
+incdir+$AVERY_PCIE/src.cxl 
+incdir+$AVERY_PCIE/src 
+incdir+$AVERY_PCIE/testbench  
+incdir+$AVERY_PCIE/src.VCS   
$AVERY_PCIE/src/avery_pkg.sv  
$AVERY_PCIE/src/apci_pkg.sv 
$AVERY_PCIE/src/apci_pkg_test.sv 
$AVERY_PCIE/src/apci_pipe_intf.sv
$AVERY_PCIE/src/apci_mpipe_box.sv
//$AVERY_PCIE/src/apci_phy.sv
//$AVERY_PCIE/src.uvm/apci_uvm_pkg.sv 
$AVERY_PCIE/src.VCS/apci_device.sv 

$AVERY_PCIE/testsuite/examples.cxl/acxlt_basic.sv
