// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_capability_extension_unit.h for the primary calling header

#include "Vtb_capability_extension_unit__pch.h"
#include "Vtb_capability_extension_unit___024root.h"

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_static(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_static\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
}

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_initial__TOP(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_initial__TOP\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.tb_capability_extension_unit__DOT__clk = 0U;
}

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_final(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_final\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__stl(Vtb_capability_extension_unit___024root* vlSelf);
#endif  // VL_DEBUG
VL_ATTR_COLD bool Vtb_capability_extension_unit___024root___eval_phase__stl(Vtb_capability_extension_unit___024root* vlSelf);

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_settle(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_settle\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    IData/*31:0*/ __VstlIterCount;
    CData/*0:0*/ __VstlContinue;
    // Body
    __VstlIterCount = 0U;
    vlSelfRef.__VstlFirstIteration = 1U;
    __VstlContinue = 1U;
    while (__VstlContinue) {
        if (VL_UNLIKELY((0x64U < __VstlIterCount))) {
#ifdef VL_DEBUG
            Vtb_capability_extension_unit___024root___dump_triggers__stl(vlSelf);
#endif
            VL_FATAL_MT("rtl/tb/tb_capability_extension_unit.sv", 13, "", "Settle region did not converge.");
        }
        __VstlIterCount = ((IData)(1U) + __VstlIterCount);
        __VstlContinue = 0U;
        if (Vtb_capability_extension_unit___024root___eval_phase__stl(vlSelf)) {
            __VstlContinue = 1U;
        }
        vlSelfRef.__VstlFirstIteration = 0U;
    }
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__stl(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___dump_triggers__stl\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VstlTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VstlTriggered.word(0U))) {
        VL_DBG_MSGF("         'stl' region trigger index 0 is active: Internal 'stl' trigger - first iteration\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___stl_sequent__TOP__0(Vtb_capability_extension_unit___024root* vlSelf);

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_stl(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_stl\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1ULL & vlSelfRef.__VstlTriggered.word(0U))) {
        Vtb_capability_extension_unit___024root___stl_sequent__TOP__0(vlSelf);
    }
}

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___stl_sequent__TOP__0(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___stl_sequent__TOP__0\n"); );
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
    // Body
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_next 
        = ((0x3eU & ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg) 
                     << 1U)) | (1U & VL_REDXOR_8((0x30U 
                                                  & (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg)))));
    vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_result 
        = (0x3fU & ((IData)((vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
                             >> 0x39U)) ^ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key)));
    vlSelfRef.tb_capability_extension_unit__DOT__req_ready 
        = (1U & ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)) 
                 | (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_ready)));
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
    tb_capability_extension_unit__DOT__dut__DOT__token_valid 
        = ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__key_valid) 
           & ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_revoked)) 
              & (0U != (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_token))));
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

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___eval_triggers__stl(Vtb_capability_extension_unit___024root* vlSelf);

VL_ATTR_COLD bool Vtb_capability_extension_unit___024root___eval_phase__stl(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_phase__stl\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ __VstlExecute;
    // Body
    Vtb_capability_extension_unit___024root___eval_triggers__stl(vlSelf);
    __VstlExecute = vlSelfRef.__VstlTriggered.any();
    if (__VstlExecute) {
        Vtb_capability_extension_unit___024root___eval_stl(vlSelf);
    }
    return (__VstlExecute);
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__act(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___dump_triggers__act\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VactTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 0 is active: @(posedge tb_capability_extension_unit.clk or negedge tb_capability_extension_unit.rst_n)\n");
    }
    if ((2ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 1 is active: @(posedge tb_capability_extension_unit.clk)\n");
    }
    if ((4ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 2 is active: @(negedge tb_capability_extension_unit.clk)\n");
    }
    if ((8ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 3 is active: @([true] __VdlySched.awaitingCurrentTime())\n");
    }
}
#endif  // VL_DEBUG

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__nba(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___dump_triggers__nba\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VnbaTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 0 is active: @(posedge tb_capability_extension_unit.clk or negedge tb_capability_extension_unit.rst_n)\n");
    }
    if ((2ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 1 is active: @(posedge tb_capability_extension_unit.clk)\n");
    }
    if ((4ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 2 is active: @(negedge tb_capability_extension_unit.clk)\n");
    }
    if ((8ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 3 is active: @([true] __VdlySched.awaitingCurrentTime())\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD void Vtb_capability_extension_unit___024root___ctor_var_reset(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___ctor_var_reset\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelf->tb_capability_extension_unit__DOT__clk = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__rst_n = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__req_valid = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__req_addr = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__req_is_cxl = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__req_access_type = VL_RAND_RESET_I(3);
    vlSelf->tb_capability_extension_unit__DOT__req_ready = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__rsp_addr = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__rsp_fault = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__rsp_status = VL_RAND_RESET_I(4);
    vlSelf->tb_capability_extension_unit__DOT__rsp_ready = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__avmm_address = VL_RAND_RESET_I(16);
    vlSelf->tb_capability_extension_unit__DOT__avmm_read = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__avmm_write = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__avmm_writedata = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__avmm_readdata = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__spdm_derived_key = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__spdm_key_valid = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__xor_secret_key = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__key_valid = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__spdm_key_loaded = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__revoke_bitmap = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__fault_capture_addr = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__fault_capture_reason = VL_RAND_RESET_I(4);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__fault_count = VL_RAND_RESET_I(32);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__lfsr_reg = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__lfsr_next = VL_RAND_RESET_I(6);
    for (int __Vi0 = 0; __Vi0 < 16; ++__Vi0) {
        VL_RAND_RESET_W(139, vlSelf->tb_capability_extension_unit__DOT__dut__DOT__shadow_reg_file[__Vi0]);
    }
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_valid = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_addr = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_real_addr = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_token = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_is_cxl = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_access_type = VL_RAND_RESET_I(3);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_has_lam = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__s1_revoked = VL_RAND_RESET_I(1);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__xor_result = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__current_status = VL_RAND_RESET_I(4);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_cmd_reg = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_status_reg = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_token_in = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_token_out = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_in = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__mmio_addr_out = VL_RAND_RESET_Q(64);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__idx = 0;
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk2__DOT__field = 0;
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk4__DOT__new_token = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk5__DOT__check_token = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk6__DOT__idx = 0;
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__revoke_token = VL_RAND_RESET_I(6);
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk7__DOT__unnamedblk8__DOT__idx = 0;
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__idx = 0;
    vlSelf->tb_capability_extension_unit__DOT__dut__DOT__unnamedblk9__DOT__field = 0;
    vlSelf->__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0 = VL_RAND_RESET_I(1);
    vlSelf->__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__rst_n__0 = VL_RAND_RESET_I(1);
}
