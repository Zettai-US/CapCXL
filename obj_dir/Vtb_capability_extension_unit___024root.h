// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtb_capability_extension_unit.h for the primary calling header

#ifndef VERILATED_VTB_CAPABILITY_EXTENSION_UNIT___024ROOT_H_
#define VERILATED_VTB_CAPABILITY_EXTENSION_UNIT___024ROOT_H_  // guard

#include "verilated.h"
#include "verilated_timing.h"


class Vtb_capability_extension_unit__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtb_capability_extension_unit___024root final : public VerilatedModule {
  public:

    // DESIGN SPECIFIC STATE
    CData/*0:0*/ tb_capability_extension_unit__DOT__clk;
    CData/*0:0*/ tb_capability_extension_unit__DOT__rst_n;
    CData/*0:0*/ tb_capability_extension_unit__DOT__req_valid;
    CData/*0:0*/ tb_capability_extension_unit__DOT__req_is_cxl;
    CData/*2:0*/ tb_capability_extension_unit__DOT__req_access_type;
    CData/*0:0*/ tb_capability_extension_unit__DOT__req_ready;
    CData/*0:0*/ tb_capability_extension_unit__DOT__rsp_fault;
    CData/*3:0*/ tb_capability_extension_unit__DOT__rsp_status;
    CData/*0:0*/ tb_capability_extension_unit__DOT__rsp_ready;
    CData/*0:0*/ tb_capability_extension_unit__DOT__avmm_read;
    CData/*0:0*/ tb_capability_extension_unit__DOT__avmm_write;
    CData/*5:0*/ tb_capability_extension_unit__DOT__spdm_derived_key;
    CData/*0:0*/ tb_capability_extension_unit__DOT__spdm_key_valid;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__key_valid;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded;
    CData/*3:0*/ tb_capability_extension_unit__DOT__dut__DOT__fault_capture_reason;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__lfsr_next;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_valid;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_token;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl;
    CData/*2:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_access_type;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_revoked;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__xor_result;
    CData/*3:0*/ tb_capability_extension_unit__DOT__dut__DOT__current_status;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk5__DOT__check_token;
    CData/*5:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__revoke_token;
    CData/*0:0*/ __VstlFirstIteration;
    CData/*0:0*/ __Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0;
    CData/*0:0*/ __Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__rst_n__0;
    CData/*0:0*/ __VactContinue;
    SData/*15:0*/ tb_capability_extension_unit__DOT__avmm_address;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__fault_count;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__unnamedblk8__DOT__idx;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx;
    IData/*31:0*/ tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field;
    IData/*31:0*/ __VactIterCount;
    QData/*63:0*/ tb_capability_extension_unit__DOT__req_addr;
    QData/*63:0*/ tb_capability_extension_unit__DOT__rsp_addr;
    QData/*63:0*/ tb_capability_extension_unit__DOT__avmm_writedata;
    QData/*63:0*/ tb_capability_extension_unit__DOT__avmm_readdata;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__fault_capture_addr;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_addr;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_cmd_reg;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_token_out;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out;
    VlUnpacked<VlWide<5>/*138:0*/, 16> tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file;
    VlDelayScheduler __VdlySched;
    VlTriggerScheduler __VtrigSched_hef08ee3c__0;
    VlTriggerScheduler __VtrigSched_hef08eefb__0;
    VlTriggerVec<1> __VstlTriggered;
    VlTriggerVec<4> __VactTriggered;
    VlTriggerVec<4> __VnbaTriggered;

    // INTERNAL VARIABLES
    Vtb_capability_extension_unit__Syms* const vlSymsp;

    // CONSTRUCTORS
    Vtb_capability_extension_unit___024root(Vtb_capability_extension_unit__Syms* symsp, const char* v__name);
    ~Vtb_capability_extension_unit___024root();
    VL_UNCOPYABLE(Vtb_capability_extension_unit___024root);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
