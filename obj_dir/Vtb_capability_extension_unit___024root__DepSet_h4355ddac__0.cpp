// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_capability_extension_unit.h for the primary calling header

#include "Vtb_capability_extension_unit__pch.h"
#include "Vtb_capability_extension_unit___024root.h"

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_initial__TOP(Vtb_capability_extension_unit___024root* vlSelf);
VlCoroutine Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__0(Vtb_capability_extension_unit___024root* vlSelf);
VlCoroutine Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__1(Vtb_capability_extension_unit___024root* vlSelf);

void Vtb_capability_extension_unit___024root___eval_initial(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_initial\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtb_capability_extension_unit___024root___eval_initial__TOP(vlSelf);
    Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__0(vlSelf);
    Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__1(vlSelf);
    vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0 
        = vlSelfRef.tb_capability_extension_unit__DOT__clk;
    vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__rst_n__0 
        = vlSelfRef.tb_capability_extension_unit__DOT__rst_n;
}

VL_INLINE_OPT VlCoroutine Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__1(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__1\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    while (1U) {
        co_await vlSelfRef.__VdlySched.delay(0x1388ULL, 
                                             nullptr, 
                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                             50);
        vlSelfRef.tb_capability_extension_unit__DOT__clk 
            = (1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__clk)));
    }
}

void Vtb_capability_extension_unit___024root___act_comb__TOP__0(Vtb_capability_extension_unit___024root* vlSelf);

void Vtb_capability_extension_unit___024root___eval_act(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_act\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((6ULL & vlSelfRef.__VactTriggered.word(0U))) {
        Vtb_capability_extension_unit___024root___act_comb__TOP__0(vlSelf);
    }
}

VL_INLINE_OPT void Vtb_capability_extension_unit___024root___act_comb__TOP__0(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___act_comb__TOP__0\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_result 
        = (0x3fU & ((IData)((vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
                             >> 0x39U)) ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)));
    vlSelfRef.tb_capability_extension_unit__DOT__req_ready 
        = (1U & ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)) 
                 | (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_ready)));
}

void Vtb_capability_extension_unit___024root___nba_sequent__TOP__0(Vtb_capability_extension_unit___024root* vlSelf);

void Vtb_capability_extension_unit___024root___eval_nba(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_nba\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        Vtb_capability_extension_unit___024root___nba_sequent__TOP__0(vlSelf);
    }
    if ((7ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        Vtb_capability_extension_unit___024root___act_comb__TOP__0(vlSelf);
    }
}

VL_INLINE_OPT void Vtb_capability_extension_unit___024root___nba_sequent__TOP__0(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___nba_sequent__TOP__0\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__token_valid;
    tb_capability_extension_unit__DOT__dut__DOT__token_valid = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__dut__DOT__checked_addr;
    tb_capability_extension_unit__DOT__dut__DOT__checked_addr = 0;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match;
    tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 0;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok;
    tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 0;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok;
    tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 0;
    CData/*0:0*/ tb_capability_extension_unit__DOT__dut__DOT__current_fault;
    tb_capability_extension_unit__DOT__dut__DOT__current_fault = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__addr;
    __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__addr = 0;
    IData/*31:0*/ __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count;
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count = 0;
    CData/*5:0*/ __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key;
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key = 0;
    CData/*0:0*/ __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded;
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded = 0;
    QData/*63:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 = 0;
    QData/*63:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 = 0;
    CData/*5:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2 = 0;
    CData/*2:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3 = 0;
    CData/*0:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4 = 0;
    CData/*0:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6 = 0;
    QData/*63:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 = 0;
    QData/*63:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 = 0;
    CData/*5:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 = 0;
    CData/*2:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10 = 0;
    CData/*0:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11 = 0;
    CData/*0:0*/ __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12;
    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12 = 0;
    CData/*3:0*/ __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12;
    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 = 0;
    CData/*0:0*/ __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v13;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v13 = 0;
    // Body
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count 
        = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_count;
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded 
        = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded;
    __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key 
        = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 = 0U;
    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v13 = 0U;
    if (vlSelfRef.tb_capability_extension_unit__DOT__rst_n) {
        if ((((IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_valid) 
              & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)) 
             | ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_write) 
                & ((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)) 
                   & (1U == (0xfU & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata))))))) {
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg 
                = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_next;
        }
        if (vlSelfRef.tb_capability_extension_unit__DOT__avmm_read) {
            if (((((((((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)) 
                       | (8U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                      | (0x10U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                     | (0x18U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                    | (0x20U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                   | (0x28U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                  | (0x38U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) 
                 | (0x40U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)))) {
                vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata 
                    = ((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                        ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_cmd_reg
                        : ((8U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                            ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg
                            : ((0x10U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                                ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in
                                : ((0x18U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                                    ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_out
                                    : ((0x20U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                                        ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in
                                        : ((0x28U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                                            ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out
                                            : ((0x38U 
                                                == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))
                                                ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_addr
                                                : (
                                                   ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_count)) 
                                                    << 4U) 
                                                   | (QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_reason))))))))));
            } else if ((0x80U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata 
                    = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap;
            } else if (((0x100U <= (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)) 
                        & (0x300U > (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx 
                    = VL_SHIFTR_III(32,32,32, ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address) 
                                               - (IData)(0x100U)), 5U);
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field 
                    = (3U & VL_SHIFTR_III(32,32,32, 
                                          ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address) 
                                           - (IData)(0x100U)), 3U));
                vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata 
                    = ((0U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field)
                        ? (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [(0xfU 
                                              & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][4U])) 
                            << 0x35U) | (((QData)((IData)(
                                                          vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                          [
                                                          (0xfU 
                                                           & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][3U])) 
                                          << 0x15U) 
                                         | ((QData)((IData)(
                                                            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                            [
                                                            (0xfU 
                                                             & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][2U])) 
                                            >> 0xbU)))
                        : ((1U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field)
                            ? (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                [(0xfU 
                                                  & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][2U])) 
                                << 0x35U) | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [
                                                              (0xfU 
                                                               & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [
                                                                (0xfU 
                                                                 & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][0U])) 
                                                >> 0xbU)))
                            : ((2U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field)
                                ? (((QData)((IData)(
                                                    (1U 
                                                     & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                     [
                                                     (0xfU 
                                                      & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][0U]))) 
                                    << 0xdU) | (QData)((IData)(
                                                               ((0x1000U 
                                                                 & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [
                                                                    (0xfU 
                                                                     & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][0U] 
                                                                    << 0xbU)) 
                                                                | ((0x1c0U 
                                                                    & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [
                                                                       (0xfU 
                                                                        & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][0U] 
                                                                       << 4U)) 
                                                                   | (0x3fU 
                                                                      & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [
                                                                         (0xfU 
                                                                          & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx)][0U] 
                                                                         >> 5U)))))))
                                : 0ULL)));
            } else {
                vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata = 0ULL;
            }
        }
        if ((((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid) 
              & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault)) 
             & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_ready))) {
            __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count 
                = ((IData)(1U) + vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_count);
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_reason 
                = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_addr 
                = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_addr;
        }
        if (vlSelfRef.tb_capability_extension_unit__DOT__req_ready) {
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl 
                = vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam 
                = (0U != (0x3fU & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
                                           >> 0x39U))));
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type 
                = vlSelfRef.tb_capability_extension_unit__DOT__req_access_type;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked 
                = ((0U != (0x3fU & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
                                            >> 0x39U)))) 
                   & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                              >> (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_result))));
            __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__addr 
                = vlSelfRef.tb_capability_extension_unit__DOT__req_addr;
            __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout 
                = __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__addr;
            __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout 
                = (0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout);
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                = __Vfunc_tb_capability_extension_unit__DOT__dut__DOT__strip_lam_bits__80__Vfuncout;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token 
                = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_result;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_addr 
                = vlSelfRef.tb_capability_extension_unit__DOT__req_addr;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid 
                = vlSelfRef.tb_capability_extension_unit__DOT__req_valid;
        }
        if (((IData)(vlSelfRef.tb_capability_extension_unit__DOT__spdm_key_valid) 
             & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded)))) {
            __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key 
                = vlSelfRef.tb_capability_extension_unit__DOT__spdm_derived_key;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__key_valid = 1U;
            __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded = 1U;
        } else if (vlSelfRef.tb_capability_extension_unit__DOT__avmm_write) {
            if ((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_cmd_reg 
                    = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
                if ((1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                   >> 3U)))) {
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                } else if ((1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                          >> 2U)))) {
                    if ((1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                       >> 1U)))) {
                        if ((1U & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata))) {
                            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                        } else {
                            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx 
                                = (0xfU & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in 
                                                   >> 0x10U)));
                            if (VL_GTS_III(32, 0x10U, vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx)) {
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 
                                    = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in;
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                                __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 = 1U;
                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 
                                    = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out;
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                                __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 = 1U;
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2 
                                    = (0x3fU & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in));
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3 
                                    = (7U & (IData)(
                                                    (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in 
                                                     >> 6U)));
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4 
                                    = (1U & (IData)(
                                                    (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in 
                                                     >> 0xcU)));
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                                __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5 
                                    = (1U & (IData)(
                                                    (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in 
                                                     >> 0xdU)));
                                __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5 
                                    = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx);
                            }
                        }
                    } else if ((1U & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata))) {
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                    } else {
                        if ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded)))) {
                            __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key 
                                = (0x3fU & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in));
                            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__key_valid = 1U;
                        }
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                    }
                } else if ((1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                          >> 1U)))) {
                    if ((1U & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata))) {
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk5__DOT__check_token 
                            = (0x3fU & ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in) 
                                        ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)));
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg 
                            = ((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk5__DOT__check_token))
                                ? 1ULL : ((1U & (IData)(
                                                        (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                                                         >> (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk5__DOT__check_token))))
                                           ? 4ULL : 0ULL));
                    } else {
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__revoke_token 
                            = (0x3fU & ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in) 
                                        ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)));
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__unnamedblk8__DOT__idx 
                            = (0xfU & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in 
                                               >> 4U)));
                        if ((0U != (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__revoke_token))) {
                            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                                = (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                                   | ((QData)((IData)(1U)) 
                                      << (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__revoke_token)));
                        }
                        __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6 
                            = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__unnamedblk8__DOT__idx);
                        __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6 = 1U;
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                    }
                } else if ((1U & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata))) {
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token 
                        = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_next;
                    if (((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token)) 
                         | ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token) 
                            == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)))) {
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token 
                            = (3U ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_next));
                    }
                    if (((0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token)) 
                         | ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token) 
                            == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)))) {
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token 
                            = ((1U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key))
                                ? 2U : 1U);
                    }
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                        = ((~ (1ULL << (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token))) 
                           & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap);
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_out 
                        = (QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token));
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out 
                        = (QData)((IData)(((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token) 
                                           ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key))));
                } else {
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
                }
            } else if ((0x10U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in 
                    = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
            } else if ((0x20U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in 
                    = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
            } else if ((0x28U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out 
                    = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
            } else if ((0x80U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap 
                    = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
            } else if (((0x100U <= (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)) 
                        & (0x300U > (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address)))) {
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx 
                    = VL_SHIFTR_III(32,32,32, ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address) 
                                               - (IData)(0x100U)), 5U);
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field 
                    = (3U & VL_SHIFTR_III(32,32,32, 
                                          ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_address) 
                                           - (IData)(0x100U)), 3U));
                if ((0U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field)) {
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 
                        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 = 1U;
                } else if ((1U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field)) {
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 
                        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata;
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 = 1U;
                } else if ((2U == vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field)) {
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 
                        = (0x3fU & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata));
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                    __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9 = 1U;
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10 
                        = (7U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                         >> 6U)));
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11 
                        = (1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                         >> 0xcU)));
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                    __VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12 
                        = (1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
                                         >> 0xdU)));
                    __VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12 
                        = (0xfU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx);
                }
            }
        }
    } else {
        __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg = 0xaU;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_reason = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_capture_addr = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_cmd_reg = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_token_out = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out = 0ULL;
        __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__key_valid = 0U;
        __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap = 0ULL;
        __VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v13 = 1U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_addr = 0ULL;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid = 0U;
    }
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__fault_count 
        = __Vdly__tb_capability_extension_unit__DOT__dut__DOT__fault_count;
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded 
        = __Vdly__tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded;
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_next 
        = ((0x3eU & ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg) 
                     << 1U)) | (1U & VL_REDXOR_8((0x30U 
                                                  & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg)))));
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key 
        = __Vdly__tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key;
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0][2U] 
            = ((0x7ffU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0][2U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0) 
                  << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0][3U] 
            = (((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0) 
                >> 0x15U) | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 
                                      >> 0x20U)) << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0][4U] 
            = ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v0 
                        >> 0x20U)) >> 0x15U);
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1][0U] 
            = ((0x7ffU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1) 
                  << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1][1U] 
            = (((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1) 
                >> 0x15U) | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 
                                      >> 0x20U)) << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1][2U] 
            = ((0xfffff800U & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1][2U]) 
               | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v1 
                           >> 0x20U)) >> 0x15U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2][0U] 
            = ((0xfffff81fU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v2) 
                  << 5U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3][0U] 
            = ((0xffffffe3U & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v3) 
                  << 2U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4][0U] 
            = ((0xfffffffdU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v4) 
                  << 1U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5][0U] 
            = ((0xfffffffeU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5][0U]) 
               | (IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v5));
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6][0U] 
            = (0xfffffffeU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
               [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v6][0U]);
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7][2U] 
            = ((0x7ffU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7][2U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7) 
                  << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7][3U] 
            = (((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7) 
                >> 0x15U) | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 
                                      >> 0x20U)) << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7][4U] 
            = ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v7 
                        >> 0x20U)) >> 0x15U);
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8][0U] 
            = ((0x7ffU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8) 
                  << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8][1U] 
            = (((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8) 
                >> 0x15U) | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 
                                      >> 0x20U)) << 0xbU));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8][2U] 
            = ((0xfffff800U & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8][2U]) 
               | ((IData)((__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v8 
                           >> 0x20U)) >> 0x15U));
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9][0U] 
            = ((0xfffff81fU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v9) 
                  << 5U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10][0U] 
            = ((0xffffffe3U & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v10) 
                  << 2U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11][0U] 
            = ((0xfffffffdU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11][0U]) 
               | ((IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v11) 
                  << 1U));
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12][0U] 
            = ((0xfffffffeU & vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                [__VdlyDim0__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12][0U]) 
               | (IData)(__VdlyVal__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v12));
    }
    if (__VdlySet__tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file__v13) {
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[1U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[1U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[1U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[1U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[1U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[2U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[2U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[2U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[2U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[2U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[3U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[3U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[3U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[3U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[3U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[4U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[4U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[4U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[4U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[4U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[5U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[5U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[5U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[5U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[5U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[6U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[6U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[6U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[6U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[6U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[7U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[7U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[7U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[7U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[7U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[8U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[8U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[8U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[8U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[8U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[9U][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[9U][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[9U][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[9U][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[9U][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xaU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xaU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xaU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xaU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xaU][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xbU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xbU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xbU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xbU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xbU][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xcU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xcU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xcU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xcU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xcU][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xdU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xdU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xdU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xdU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xdU][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xeU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xeU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xeU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xeU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xeU][4U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xfU][0U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xfU][1U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xfU][2U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xfU][3U] = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[0xfU][4U] = 0U;
    }
    tb_capability_extension_unit__DOT__dut__DOT__token_valid 
        = ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__key_valid) 
           & ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked)) 
              & (0U != (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token))));
    tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 0U;
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [0U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [0U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [1U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [1U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [1U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [2U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [2U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [2U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [3U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [3U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [3U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [4U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [4U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [4U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [5U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [5U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [5U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [6U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [6U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [6U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [7U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [7U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [7U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [8U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [8U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [8U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [9U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [9U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [9U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xaU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xaU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xaU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xbU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xbU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xbU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xcU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xcU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xcU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xdU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xdU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xdU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
    }
    tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 0U;
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [0U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [0U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [0U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [0U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [0U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [0U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [1U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [1U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [1U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [1U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [1U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [1U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [1U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [1U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [1U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [2U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [2U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [2U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [2U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [2U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [2U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [2U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [2U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [2U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [3U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [3U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [3U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [3U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [3U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [3U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [3U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [3U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [3U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [4U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [4U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [4U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [4U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [4U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [4U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [4U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [4U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [4U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [5U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [5U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [5U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [5U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [5U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [5U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [5U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [5U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [5U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [6U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [6U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [6U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [6U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [6U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [6U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [6U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [6U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [6U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [7U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [7U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [7U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [7U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [7U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [7U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [7U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [7U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [7U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [8U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [8U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [8U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [8U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [8U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [8U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [8U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [8U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [8U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [9U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [9U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [9U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [9U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [9U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [9U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [9U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [9U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [9U][0U])) 
                                                >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xaU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xaU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xaU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xaU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xaU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xaU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xaU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xaU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xaU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xbU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xbU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xbU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xbU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xbU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xbU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xbU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xbU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xbU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xcU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xcU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xcU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xcU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xcU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xcU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xcU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xcU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xcU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xdU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xdU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xdU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xdU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xdU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xdU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xdU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xdU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xdU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xeU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xeU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xeU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xeU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xeU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xeU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xeU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xeU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xeU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
        }
    }
    tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 0U;
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [0U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [0U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [0U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [0U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [0U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [0U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [1U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [1U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [1U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [1U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [1U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [1U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [1U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [1U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [1U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [1U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [1U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [2U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [2U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [2U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [2U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [2U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [2U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [2U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [2U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [2U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [2U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [2U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [3U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [3U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [3U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [3U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [3U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [3U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [3U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [3U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [3U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [3U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [3U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [4U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [4U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [4U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [4U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [4U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [4U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [4U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [4U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [4U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [4U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [4U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [5U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [5U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [5U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [5U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [5U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [5U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [5U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [5U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [5U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [5U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [5U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [6U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [6U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [6U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [6U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [6U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [6U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [6U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [6U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [6U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [6U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [6U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [7U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [7U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [7U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [7U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [7U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [7U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [7U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [7U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [7U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [7U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [7U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [8U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [8U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [8U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [8U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [8U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [8U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [8U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [8U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [8U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [8U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [8U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [9U][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                      [9U][0U] >> 1U)) & ((0x3fU & 
                                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                            [9U][0U] 
                                            >> 5U)) 
                                          == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [9U][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [9U][3U])) << 0x15U) 
                     | ((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                        [9U][2U])) 
                        >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                       < (((QData)((IData)(
                                                           vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                           [9U][2U])) 
                                           << 0x35U) 
                                          | (((QData)((IData)(
                                                              vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                              [9U][1U])) 
                                              << 0x15U) 
                                             | ((QData)((IData)(
                                                                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                [9U][0U])) 
                                                >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [9U][0U] << 0x1eU) | (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [9U][0U] 
                                                  >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xaU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xaU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xaU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xaU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xaU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xaU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xaU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xaU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xaU][0U])) 
                                                         >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xaU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xaU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xbU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xbU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xbU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xbU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xbU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xbU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xbU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xbU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xbU][0U])) 
                                                         >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xbU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xbU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xcU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xcU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xcU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xcU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xcU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xcU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xcU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xcU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xcU][0U])) 
                                                         >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xcU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xcU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xdU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xdU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xdU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xdU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xdU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xdU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xdU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xdU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xdU][0U])) 
                                                         >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xdU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xdU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xeU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xeU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xeU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xeU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xeU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xeU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xeU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xeU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xeU][0U])) 
                                                         >> 0xbU)))))) {
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xeU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xeU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
          [0xfU][0U] & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                        [0xfU][0U] >> 1U)) & ((0x3fU 
                                               & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                  [0xfU][0U] 
                                                  >> 5U)) 
                                              == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token)))) {
        tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match = 1U;
        if (((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
              >= (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                   [0xfU][4U])) << 0x35U) 
                  | (((QData)((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                      [0xfU][3U])) 
                      << 0x15U) | ((QData)((IData)(
                                                   vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                   [0xfU][2U])) 
                                   >> 0xbU)))) & (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr 
                                                  < 
                                                  (((QData)((IData)(
                                                                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                    [0xfU][2U])) 
                                                    << 0x35U) 
                                                   | (((QData)((IData)(
                                                                       vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                       [0xfU][1U])) 
                                                       << 0x15U) 
                                                      | ((QData)((IData)(
                                                                         vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                                                                         [0xfU][0U])) 
                                                         >> 0xbU)))))) {
            tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok = 1U;
            if ((0U != ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_access_type) 
                        & ((vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xfU][0U] << 0x1eU) | 
                           (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file
                            [0xfU][0U] >> 2U))))) {
                tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok = 1U;
            }
        }
    }
    tb_capability_extension_unit__DOT__dut__DOT__current_fault = 0U;
    if ((((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid) 
          & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl)) 
         & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam)))) {
        tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
        vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
            = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 1U;
    } else if (((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid) 
                & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam))) {
        if (vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked) {
            tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
            vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 4U;
        } else if (tb_capability_extension_unit__DOT__dut__DOT__token_valid) {
            if (tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match) {
                if (tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok) {
                    if ((1U & (~ (IData)(tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok)))) {
                        tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
                        vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                            = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 3U;
                    } else {
                        vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                            = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
                        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
                    }
                } else {
                    tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
                    vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                        = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
                    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 2U;
                }
            } else {
                tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
                vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                    = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
                vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 1U;
            }
        } else {
            tb_capability_extension_unit__DOT__dut__DOT__current_fault = 1U;
            vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
                = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
            vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 1U;
        }
    } else {
        vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault 
            = tb_capability_extension_unit__DOT__dut__DOT__current_fault;
        vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status = 0U;
    }
    vlSelfRef.tb_capability_extension_unit__DOT__rsp_status 
        = vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__current_status;
    tb_capability_extension_unit__DOT__dut__DOT__checked_addr 
        = ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam)
            ? vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr
            : vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_addr);
    vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
        = tb_capability_extension_unit__DOT__dut__DOT__checked_addr;
    if ((1U & (~ (((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid) 
                   & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl)) 
                  & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam)))))) {
        if (((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid) 
             & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam))) {
            if ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked)))) {
                if (tb_capability_extension_unit__DOT__dut__DOT__token_valid) {
                    if (tb_capability_extension_unit__DOT__dut__DOT__shadow_token_match) {
                        if (tb_capability_extension_unit__DOT__dut__DOT__shadow_bounds_ok) {
                            if (tb_capability_extension_unit__DOT__dut__DOT__shadow_perms_ok) {
                                vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
                                    = (0x200000000000000ULL 
                                       | vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr);
                            }
                        }
                    }
                }
            }
        }
    }
}

void Vtb_capability_extension_unit___024root___timing_resume(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___timing_resume\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((2ULL & vlSelfRef.__VactTriggered.word(0U))) {
        vlSelfRef.__VtrigSched_hef08ee3c__0.resume(
                                                   "@(posedge tb_capability_extension_unit.clk)");
    }
    if ((4ULL & vlSelfRef.__VactTriggered.word(0U))) {
        vlSelfRef.__VtrigSched_hef08eefb__0.resume(
                                                   "@(negedge tb_capability_extension_unit.clk)");
    }
    if ((8ULL & vlSelfRef.__VactTriggered.word(0U))) {
        vlSelfRef.__VdlySched.resume();
    }
}

void Vtb_capability_extension_unit___024root___timing_commit(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___timing_commit\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((! (2ULL & vlSelfRef.__VactTriggered.word(0U)))) {
        vlSelfRef.__VtrigSched_hef08ee3c__0.commit(
                                                   "@(posedge tb_capability_extension_unit.clk)");
    }
    if ((! (4ULL & vlSelfRef.__VactTriggered.word(0U)))) {
        vlSelfRef.__VtrigSched_hef08eefb__0.commit(
                                                   "@(negedge tb_capability_extension_unit.clk)");
    }
}

void Vtb_capability_extension_unit___024root___eval_triggers__act(Vtb_capability_extension_unit___024root* vlSelf);

bool Vtb_capability_extension_unit___024root___eval_phase__act(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_phase__act\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    VlTriggerVec<4> __VpreTriggered;
    CData/*0:0*/ __VactExecute;
    // Body
    Vtb_capability_extension_unit___024root___eval_triggers__act(vlSelf);
    Vtb_capability_extension_unit___024root___timing_commit(vlSelf);
    __VactExecute = vlSelfRef.__VactTriggered.any();
    if (__VactExecute) {
        __VpreTriggered.andNot(vlSelfRef.__VactTriggered, vlSelfRef.__VnbaTriggered);
        vlSelfRef.__VnbaTriggered.thisOr(vlSelfRef.__VactTriggered);
        Vtb_capability_extension_unit___024root___timing_resume(vlSelf);
        Vtb_capability_extension_unit___024root___eval_act(vlSelf);
    }
    return (__VactExecute);
}

bool Vtb_capability_extension_unit___024root___eval_phase__nba(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_phase__nba\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ __VnbaExecute;
    // Body
    __VnbaExecute = vlSelfRef.__VnbaTriggered.any();
    if (__VnbaExecute) {
        Vtb_capability_extension_unit___024root___eval_nba(vlSelf);
        vlSelfRef.__VnbaTriggered.clear();
    }
    return (__VnbaExecute);
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__nba(Vtb_capability_extension_unit___024root* vlSelf);
#endif  // VL_DEBUG
#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__act(Vtb_capability_extension_unit___024root* vlSelf);
#endif  // VL_DEBUG

void Vtb_capability_extension_unit___024root___eval(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    IData/*31:0*/ __VnbaIterCount;
    CData/*0:0*/ __VnbaContinue;
    // Body
    __VnbaIterCount = 0U;
    __VnbaContinue = 1U;
    while (__VnbaContinue) {
        if (VL_UNLIKELY((0x64U < __VnbaIterCount))) {
#ifdef VL_DEBUG
            Vtb_capability_extension_unit___024root___dump_triggers__nba(vlSelf);
#endif
            VL_FATAL_MT("rtl/tb/tb_capability_extension_unit.sv", 13, "", "NBA region did not converge.");
        }
        __VnbaIterCount = ((IData)(1U) + __VnbaIterCount);
        __VnbaContinue = 0U;
        vlSelfRef.__VactIterCount = 0U;
        vlSelfRef.__VactContinue = 1U;
        while (vlSelfRef.__VactContinue) {
            if (VL_UNLIKELY((0x64U < vlSelfRef.__VactIterCount))) {
#ifdef VL_DEBUG
                Vtb_capability_extension_unit___024root___dump_triggers__act(vlSelf);
#endif
                VL_FATAL_MT("rtl/tb/tb_capability_extension_unit.sv", 13, "", "Active region did not converge.");
            }
            vlSelfRef.__VactIterCount = ((IData)(1U) 
                                         + vlSelfRef.__VactIterCount);
            vlSelfRef.__VactContinue = 0U;
            if (Vtb_capability_extension_unit___024root___eval_phase__act(vlSelf)) {
                vlSelfRef.__VactContinue = 1U;
            }
        }
        if (Vtb_capability_extension_unit___024root___eval_phase__nba(vlSelf)) {
            __VnbaContinue = 1U;
        }
    }
}

#ifdef VL_DEBUG
void Vtb_capability_extension_unit___024root___eval_debug_assertions(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_debug_assertions\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
}
#endif  // VL_DEBUG
