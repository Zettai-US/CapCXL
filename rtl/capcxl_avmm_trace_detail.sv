// Passive, native-clock observations. Only configuration POR erases history.
module capcxl_avmm_trace_detail (
  input logic clk, reset_n, interface_reset_n,
  input logic [21:0] address,
  input logic read, write, waitrequest, readdatavalid,
  input logic [7:0] byteenable,
  input logic [63:0] writedata,
  output logic [511:0] detail
);
  (* async_reg = "true" *) logic [1:0] reset_release;
  wire local_reset_n = reset_release[1];
  (* preserve *) logic [63:0] cycles, first_offer_cycle, last_accept_cycle;
  (* preserve *) logic [31:0] offered_writes, accepted_writes;
  (* preserve *) logic [31:0] write_stall_cycles, max_write_stall, current_write_stall;
  (* preserve *) logic [31:0] last_offer, last_accept;
  (* preserve *) logic [63:0] last_offer_data, last_accept_data;
  (* preserve *) logic [15:0] interface_reset_falls;
  (* preserve *) logic first_offer_seen;
  (* preserve *) logic offered_write_event, accepted_write_event;
  (* preserve *) logic read_offer_level, read_accept_event, read_response_event;
  logic previous_write, previous_accept, previous_interface_reset_n;
  wire write_level = interface_reset_n && write;
  wire accept_write = write_level && !waitrequest;
  // A held blocked request is one offer; consecutive accepted beats are distinct.
  wire new_offer = write_level && (!previous_write || previous_accept);
  wire [31:0] next_stall = current_write_stall == 32'hffffffff
      ? current_write_stall : current_write_stall + 1'b1;

  always_ff @(posedge clk or negedge reset_n)
    if (!reset_n) reset_release <= 0;
    else reset_release <= {reset_release[0], 1'b1};

  always_ff @(posedge clk or negedge local_reset_n) begin
    if (!local_reset_n) begin
      cycles <= 0;
      first_offer_cycle <= 0;
      last_accept_cycle <= 0;
      offered_writes <= 0;
      accepted_writes <= 0;
      write_stall_cycles <= 0;
      max_write_stall <= 0;
      current_write_stall <= 0;
      last_offer <= 0;
      last_accept <= 0;
      last_offer_data <= 0;
      last_accept_data <= 0;
      interface_reset_falls <= 0;
      first_offer_seen <= 0;
      previous_write <= 0;
      previous_accept <= 0;
      previous_interface_reset_n <= 0;
      offered_write_event <= 0;
      accepted_write_event <= 0;
      read_offer_level <= 0;
      read_accept_event <= 0;
      read_response_event <= 0;
    end else begin
      cycles <= cycles + 1'b1;
      previous_write <= write_level;
      previous_accept <= accept_write;
      previous_interface_reset_n <= interface_reset_n;
      offered_write_event <= new_offer;
      accepted_write_event <= accept_write;
      read_offer_level <= interface_reset_n && read;
      read_accept_event <= interface_reset_n && read && !waitrequest;
      read_response_event <= interface_reset_n && readdatavalid;
      if (previous_interface_reset_n && !interface_reset_n)
        interface_reset_falls <= interface_reset_falls + 1'b1;
      if (new_offer) begin
        offered_writes <= offered_writes + 1'b1;
        last_offer <= {1'b1, 1'b0, byteenable, address};
        last_offer_data <= writedata;
        if (!first_offer_seen) begin
          first_offer_seen <= 1;
          first_offer_cycle <= cycles;
        end
      end
      if (accept_write) begin
        accepted_writes <= accepted_writes + 1'b1;
        last_accept <= {1'b1, 1'b0, byteenable, address};
        last_accept_data <= writedata;
        last_accept_cycle <= cycles;
      end
      if (write_level && waitrequest) begin
        write_stall_cycles <= write_stall_cycles + 1'b1;
        current_write_stall <= next_stall;
        if (next_stall > max_write_stall) max_write_stall <= next_stall;
      end else current_write_stall <= 0;
    end
  end

  always_comb begin
    detail = '0;
    detail[0*32 +: 32] = offered_writes;
    detail[1*32 +: 32] = accepted_writes;
    detail[2*32 +: 32] = write_stall_cycles;
    detail[3*32 +: 32] = max_write_stall;
    detail[4*32 +: 32] = last_offer;
    detail[5*32 +: 64] = last_offer_data;
    detail[7*32 +: 32] = last_accept;
    detail[8*32 +: 64] = last_accept_data;
    detail[10*32 +: 64] = first_offer_cycle;
    detail[12*32 +: 64] = last_accept_cycle;
    detail[14*32 +: 32] = current_write_stall;
    detail[15*32 +: 32] = {8'b0, interface_reset_falls, 1'b0,
        read_response_event, read_accept_event, read_offer_level,
        accepted_write_event, offered_write_event, first_offer_seen, interface_reset_n};
  end
endmodule
