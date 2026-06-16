// Two independent one-link CXL subsystem environments against two x8 PCIe links.
// This avoids using one svt_cxl_subsystem_link_configuration with
// SVT_CXL_SUBSYSTEM_MAX_NUM_LINKS=2, which trips single-subsystem constraints
// in the basic_sys example.

`ifndef GUARD_CXL_X8X8_TWO_ENV_SMOKE_SV
`define GUARD_CXL_X8X8_TWO_ENV_SMOKE_SV

class cxl_x8x8_two_env_smoke extends `SVT_CXL_SUBSYSTEM_TEST_BASE;

  `uvm_component_utils(cxl_x8x8_two_env_smoke)

  `SVT_CXL_SUBSYSTEM_TEST_CONFIGURATION_TYPE cust_cfg1;
  `SVT_CXL_SUBSYSTEM_TEST_ENV env1;
  svt_cxl_subsystem_link_status link_status1;

`ifndef SVT_CXL_SUBSYSTEM_DISABLE_PCIE_VIP
  virtual svt_pcie_if link1_vif_0;
  virtual svt_pcie_if link1_vif_1;
`endif

  function new(string name = "cxl_x8x8_two_env_smoke", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    cust_cfg1 = `SVT_CXL_SUBSYSTEM_TEST_CONFIGURATION_TYPE::type_id::create("cust_cfg1");
    cust_cfg1.num_subsystem_links = 1;
`ifndef SVT_PCIE_TEST_SUITE_RC_IS_DUT
    cust_cfg1.set_dut_type(`SVT_CXL_SUBSYSTEM_TEST_CONFIGURATION_TYPE::`SVT_CXL_SUBSYSTEM_SNPS_DUT_TYPE,
                           svt_cxl_subsystem_configuration::DEVICE_SUBSYSTEM);
`else
    cust_cfg1.set_dut_type(`SVT_CXL_SUBSYSTEM_TEST_CONFIGURATION_TYPE::`SVT_CXL_SUBSYSTEM_SNPS_DUT_TYPE,
                           svt_cxl_subsystem_configuration::HOST_SUBSYSTEM);
`endif

    cust_cfg1.process_global_plusargs();
    cust_cfg1.set_cxl_subsystem_env_host_cfg(0, svt_cxl_subsystem_configuration::FULL_STACK);
    cust_cfg1.set_cxl_subsystem_env_device_cfg(1, svt_cxl_subsystem_configuration::FULL_STACK);

`ifndef SVT_CXL_SUBSYSTEM_DISABLE_PCIE_VIP
    if (!svt_config_object_db#(virtual svt_pcie_if)::get(this, "", "link_1_vif_0", link1_vif_0)) begin
      `uvm_fatal("X8X8_TOPOLOGY", "link_1_vif_0 was not exported by the topology")
    end
    if (!svt_config_object_db#(virtual svt_pcie_if)::get(this, "", "link_1_vif_1", link1_vif_1)) begin
      `uvm_fatal("X8X8_TOPOLOGY", "link_1_vif_1 was not exported by the topology")
    end
    if (link1_vif_0.device_is_root) begin
      assign_pcie_vifs_to_cfg(cust_cfg1, 0, link1_vif_0, link1_vif_1);
    end else begin
      assign_pcie_vifs_to_cfg(cust_cfg1, 0, link1_vif_1, link1_vif_0);
    end
`endif

    link_status1 = svt_cxl_subsystem_link_status::type_id::create("link_status1");
    svt_config_object_db#(`SVT_CXL_SUBSYSTEM_TEST_CONFIGURATION_TYPE)::set(this, "env1", "cfg", cust_cfg1);
    svt_config_object_db#(svt_cxl_subsystem_link_status)::set(this, "env1", "link_status", link_status1);
    env1 = `SVT_CXL_SUBSYSTEM_TEST_ENV::type_id::create("env1", this);
  endfunction

  task cxl_test_main_phase();
    `uvm_info("X8X8_TOPOLOGY",
              "Built two independent one-link CXL subsystem environments: env/link0 and env1/link1.",
              UVM_LOW)
  endtask

endclass

`endif
