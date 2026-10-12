// ############################################################################
// altera_start_of_header
//
// ALTERA CONFIDENTIAL
// Copyright 2025 Altera Corporation
//
// The source code contained or described herein and all documents related
// to the source code ("Material") are owned by Altera Corporation or
// its suppliers or licensors. Title to the Material remains with Altera
// Corporation or its suppliers and licensors. The Material contains trade
// secrets and proprietary and confidential information of Altera or its
// suppliers and licensors. The Material is protected by worldwide copyright
// and trade secret laws and treaty provisions. No part of the Material
// may be used, copied, reproduced, modified, published, uploaded, posted,
// transmitted, distributed, or disclosed in any way without Altera's prior
// express written permission.
//
// No license under any patent, copyright, trade secret or other alteralectual
// property right is granted to or conferred upon you by disclosure or
// delivery of the Materials, either expressly, by implication, inducement,
// estoppel or otherwise. Any license under such alteralectual property
// rights must be express and approved by Altera in writing.
//
// altera_end_of_header
// ############################################################################

// ##########################################################################
//
// Overview
// --------
// Synchronization register chain used when synchronizing a signal to a new
// clock. The number of registers needed depends on the technology and the
// frequency. This block implements a number of registers set per technology,
// with the possibility of an instance adding extra registers when this is
// needed. The first register is marked as synchronization register using an
// Altera specific attribute, all registers a protected from optimization.
//
// ##########################################################################

`default_nettype none

module alt_sync_regs
#(
  parameter int   WIDTH    = 1,
  parameter int   REGS     = 0,
  parameter logic INIT_VAL = 1'bX,
  parameter logic RST_VAL  = 1'b0
 )
(
  input  var logic             clk_i,
  input  var logic             srst_i,
  input  var logic [WIDTH-1:0] d_i,
  output     logic [WIDTH-1:0] q_o
);

  import alt_tech_cfg_p::SYNC_REG_CHAIN_LEN;

  logic srst_loc;
  (* altera_attribute = {"-name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW; -name SYNCHRONIZER_IDENTIFICATION FORCED; -name DONT_MERGE_REGISTER ON; -name PRESERVE_REGISTER ON  "} *) logic [WIDTH-1:0] d_d1;
  (* altera_attribute = {"-name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW; -name DONT_MERGE_REGISTER ON; -name PRESERVE_REGISTER ON"} *) logic [WIDTH-1:0] sync_reg_chain[SYNC_REG_CHAIN_LEN+REGS-1];

  always_ff @(posedge clk_i) srst_loc <= srst_i;

  always_ff @(posedge clk_i) begin : gen_regs
    d_d1 <= d_i;
    sync_reg_chain[0] <= d_d1;
    for (int i=$high(sync_reg_chain);i>0;i--)
        sync_reg_chain[i] <= sync_reg_chain[i-1];
    if (srst_loc) begin
      d_d1 <= '{default:RST_VAL};
      sync_reg_chain <= '{default:RST_VAL};
    end
  end : gen_regs

  assign q_o = sync_reg_chain[$high(sync_reg_chain)];

endmodule : alt_sync_regs

`default_nettype wire
