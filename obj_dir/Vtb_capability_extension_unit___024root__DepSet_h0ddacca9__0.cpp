// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_capability_extension_unit.h for the primary calling header

#include "Vtb_capability_extension_unit__pch.h"
#include "Vtb_capability_extension_unit__Syms.h"
#include "Vtb_capability_extension_unit___024root.h"

VL_INLINE_OPT VlCoroutine Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__0(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_initial__TOP__Vtiming__0\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*5:0*/ tb_capability_extension_unit__DOT__secret_key;
    tb_capability_extension_unit__DOT__secret_key = 0;
    CData/*5:0*/ tb_capability_extension_unit__DOT__cap_token;
    tb_capability_extension_unit__DOT__cap_token = 0;
    CData/*5:0*/ tb_capability_extension_unit__DOT__cap_lam;
    tb_capability_extension_unit__DOT__cap_lam = 0;
    IData/*31:0*/ tb_capability_extension_unit__DOT__pass_count;
    tb_capability_extension_unit__DOT__pass_count = 0;
    IData/*31:0*/ tb_capability_extension_unit__DOT__fail_count;
    tb_capability_extension_unit__DOT__fail_count = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk1__DOT__status;
    tb_capability_extension_unit__DOT__unnamedblk1__DOT__status = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk2__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk2__DOT__test_addr = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr;
    tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk3__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__test_addr = 0;
    CData/*5:0*/ tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_token;
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_token = 0;
    CData/*5:0*/ tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_lam;
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_lam = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token;
    tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam;
    tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_token;
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_token = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_lam;
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_lam = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk7__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__test_addr = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info;
    tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk9__DOT__bitmap;
    tb_capability_extension_unit__DOT__unnamedblk9__DOT__bitmap = 0;
    QData/*63:0*/ tb_capability_extension_unit__DOT__unnamedblk10__DOT__test_addr;
    tb_capability_extension_unit__DOT__unnamedblk10__DOT__test_addr = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__data = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__3__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__3__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__3__condition = 0;
    IData/*31:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__idx;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__idx = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__base;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__base = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__bound;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__bound = 0;
    CData/*5:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__tok;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__tok = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__perms;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__perms = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__data = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout = 0;
    IData/*31:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__idx;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__idx = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__tok;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__tok = 0;
    CData/*2:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__perms;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__perms = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__data = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__11__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__11__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__11__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__13__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__13__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__13__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__14__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__14__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__14__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__15__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__15__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__15__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__16__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__16__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__16__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__17__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__17__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__17__condition = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__19__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__19__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__19__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__21__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__21__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__21__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__22__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__22__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__22__condition = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__23__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__23__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__23__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__25__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__25__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__25__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__26__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__26__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__26__condition = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__27__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__27__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__27__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__29__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__29__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__29__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__30__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__30__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__30__condition = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__32__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__32__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__32__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__34__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__34__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__34__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__35__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__35__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__35__condition = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__37__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__37__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__37__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__39__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__39__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__39__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__40__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__40__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__40__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__data = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__44__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__44__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__44__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__45__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__45__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__45__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__46__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__46__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__46__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__data = 0;
    IData/*31:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__idx;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__idx = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__base;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__base = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__bound;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__bound = 0;
    CData/*5:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__tok;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__tok = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__perms;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__perms = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__data = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout = 0;
    IData/*31:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__idx;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__idx = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__tok;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__tok = 0;
    CData/*2:0*/ __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__perms;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__perms = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__data = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__57__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__57__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__57__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__59__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__59__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__59__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__data = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__63__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__63__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__63__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__65__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__65__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__65__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__66__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__66__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__66__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__data = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__68__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__68__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__68__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__data = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__70__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__70__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__70__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__data = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__72__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__72__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__72__condition = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__data = 0;
    SData/*15:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__addr;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__addr = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__data = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout = 0;
    QData/*63:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__addr = 0;
    CData/*5:0*/ __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__lam = 0;
    QData/*63:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__76__addr;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__addr = 0;
    CData/*2:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__76__access;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__access = 0;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__send_request__76__is_cxl;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__is_cxl = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__78__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__78__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__78__condition = 0;
    std::string __Vtask_tb_capability_extension_unit__DOT__check__79__name;
    CData/*0:0*/ __Vtask_tb_capability_extension_unit__DOT__check__79__condition;
    __Vtask_tb_capability_extension_unit__DOT__check__79__condition = 0;
    // Body
    VL_WRITEF_NX("=== CEU Testbench Start ===\n",0);
    tb_capability_extension_unit__DOT__pass_count = 0U;
    tb_capability_extension_unit__DOT__fail_count = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__rst_n = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr = 0ULL;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__rsp_ready = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata = 0ULL;
    vlSelfRef.tb_capability_extension_unit__DOT__spdm_derived_key = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__spdm_key_valid = 0U;
    tb_capability_extension_unit__DOT__secret_key = 0x3fU;
    tb_capability_extension_unit__DOT__cap_token = 0x12U;
    tb_capability_extension_unit__DOT__cap_lam = 0x2dU;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         175);
    vlSelfRef.tb_capability_extension_unit__DOT__rst_n = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         177);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         177);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         177);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         177);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         177);
    VL_WRITEF_NX("\n--- Test 1: Set XOR secret key ---\n",0);
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__data 
        = (QData)((IData)(tb_capability_extension_unit__DOT__secret_key));
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__addr = 0x10U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__0__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__data = 4ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__1__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         185);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         185);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         185);
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__addr = 8U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk1__DOT__status 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__2__data;
    __Vtask_tb_capability_extension_unit__DOT__check__3__condition 
        = (0U == (0xfU & (IData)(tb_capability_extension_unit__DOT__unnamedblk1__DOT__status)));
    __Vtask_tb_capability_extension_unit__DOT__check__3__name = 
        std::string{"Key set returns OK"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__3__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__3__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__3__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 2: Valid tagged access ---\n",0);
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__perms = 3U;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__tok 
        = tb_capability_extension_unit__DOT__cap_token;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__bound = 0x10002000ULL;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__base = 0x10000000ULL;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__idx = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__data 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__base;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__addr = 0x20U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__5__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__data 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__bound;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__addr = 0x28U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__6__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__perms 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__perms;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__tok 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__tok;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__idx 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__4__idx;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout = 0ULL;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout 
        = ((0xfffffffffffffe00ULL & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout) 
           | (IData)((IData)((((IData)(__Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__perms) 
                               << 6U) | (IData)(__Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__tok)))));
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout 
        = (0x3000ULL | __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout);
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout 
        = ((0xfffffffffff0ffffULL & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout) 
           | ((QData)((IData)((0xfU & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__idx))) 
              << 0x10U));
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__data 
        = __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__8__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__addr = 0x10U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__7__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__data = 6ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__9__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__lam 
        = tb_capability_extension_unit__DOT__cap_lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__addr = 0x10000080ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__10__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk2__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__10__Vfuncout;
    tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr = 0x10000080ULL;
    tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr 
        = (0x200000000000000ULL | tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr);
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__11__addr 
        = tb_capability_extension_unit__DOT__unnamedblk2__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__11__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__11__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__11__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__13__condition 
        = (1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault)));
    __Vtask_tb_capability_extension_unit__DOT__check__13__name = 
        std::string{"Valid token - no fault"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__13__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__13__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__13__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__14__condition 
        = (0U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__14__name = 
        std::string{"Valid token - status OK"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__14__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__14__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__14__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__15__condition 
        = (1U & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
                         >> 0x39U)));
    __Vtask_tb_capability_extension_unit__DOT__check__15__name = 
        std::string{"Valid token - C-bit set"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__15__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__15__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__15__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__16__condition 
        = (0U == (0x1fU & (IData)((vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
                                   >> 0x3aU))));
    __Vtask_tb_capability_extension_unit__DOT__check__16__name = 
        std::string{"Valid token - upper LAM bits zeroed"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__16__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__16__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__16__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__17__condition 
        = (vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
           == tb_capability_extension_unit__DOT__unnamedblk2__DOT__expected_addr);
    __Vtask_tb_capability_extension_unit__DOT__check__17__name = 
        std::string{"Valid token - address stripped then protected"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__17__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__17__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__17__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 3: Forged token (OS attack) ---\n",0);
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_token = 5U;
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_lam 
        = ((IData)(tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_token) 
           ^ (IData)(tb_capability_extension_unit__DOT__secret_key));
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__lam 
        = tb_capability_extension_unit__DOT__unnamedblk3__DOT__forged_lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__addr = 0x10000100ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__18__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk3__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__18__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__19__addr 
        = tb_capability_extension_unit__DOT__unnamedblk3__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__19__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__19__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__19__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__21__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__21__name = 
        std::string{"Forged token - fault raised"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__21__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__21__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__21__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__22__condition 
        = (1U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__22__name = 
        std::string{"Forged token - FAULT status"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__22__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__22__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__22__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 4: Untagged request handling ---\n",0);
    tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr = 0x10000180ULL;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__23__addr 
        = tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__23__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__23__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__23__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__25__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__25__name = 
        std::string{"No LAM CXL - fault raised"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__25__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__25__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__25__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__26__condition 
        = (1U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__26__name = 
        std::string{"No LAM CXL - FAULT status"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__26__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__26__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__26__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__is_cxl = 0U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__27__addr 
        = tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__27__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__27__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__27__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__29__condition 
        = (1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault)));
    __Vtask_tb_capability_extension_unit__DOT__check__29__name = 
        std::string{"No LAM local - passes through"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__29__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__29__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__29__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__30__condition 
        = (vlSelfRef.tb_capability_extension_unit__DOT__rsp_addr 
           == tb_capability_extension_unit__DOT__unnamedblk4__DOT__test_addr);
    __Vtask_tb_capability_extension_unit__DOT__check__30__name = 
        std::string{"No LAM local - address unchanged"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__30__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__30__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__30__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 5: Bounds and permissions ---\n",0);
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__lam 
        = tb_capability_extension_unit__DOT__cap_lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__addr = 0x10002010ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__31__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__31__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__32__addr 
        = tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__32__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__32__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__32__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__34__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__34__name = 
        std::string{"Out-of-bounds - fault raised"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__34__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__34__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__34__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__35__condition 
        = (2U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__35__name = 
        std::string{"Out-of-bounds - BOUNDS status"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__35__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__35__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__35__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__lam 
        = tb_capability_extension_unit__DOT__cap_lam;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__addr = 0x10000200ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__36__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__36__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__access = 4U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__37__addr 
        = tb_capability_extension_unit__DOT__unnamedblk5__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__37__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__37__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__37__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__39__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__39__name = 
        std::string{"Permission miss - fault raised"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__39__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__39__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__39__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__40__condition 
        = (3U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__40__name = 
        std::string{"Permission miss - PERM status"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__40__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__40__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__40__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 6: Token generation via doorbell ---\n",0);
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__data = 1ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__41__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         283);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         283);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         283);
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__addr = 0x18U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__42__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__addr = 0x28U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__43__data;
    __Vtask_tb_capability_extension_unit__DOT__check__44__condition 
        = (0U != (0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token)));
    __Vtask_tb_capability_extension_unit__DOT__check__44__name = 
        std::string{"Generated token is non-zero"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__44__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__44__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__44__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__45__condition 
        = (0U != (0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam)));
    __Vtask_tb_capability_extension_unit__DOT__check__45__name = 
        std::string{"Generated LAM is non-zero"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__45__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__45__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__45__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__46__condition 
        = ((0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam)) 
           == (0x3fU & ((IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token) 
                        ^ (IData)(tb_capability_extension_unit__DOT__secret_key))));
    __Vtask_tb_capability_extension_unit__DOT__check__46__name = 
        std::string{"Generated LAM equals token XOR key"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__46__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__46__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__46__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("  Generated token: 0x%02x, LAM value: 0x%02x\n\n--- Test 7: Token revocation bitmap ---\n",0,
                 6,(0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_token)),
                 6,(0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk6__DOT__gen_lam)));
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__data = 1ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__47__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         306);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         306);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         306);
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__addr = 0x18U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_token 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__48__data;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__addr = 0x28U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_lam 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__49__data;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__perms = 3U;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__tok 
        = (0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_token));
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__bound = 0x30001000ULL;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__base = 0x30000000ULL;
    __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__idx = 1U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__data 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__base;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__addr = 0x20U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__51__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__data 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__bound;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__addr = 0x28U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__52__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__perms 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__perms;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__tok 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__tok;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__idx 
        = __Vtask_tb_capability_extension_unit__DOT__set_shadow__50__idx;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout = 0ULL;
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout 
        = ((0xfffffffffffffe00ULL & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout) 
           | (IData)((IData)((((IData)(__Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__perms) 
                               << 6U) | (IData)(__Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__tok)))));
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout 
        = (0x3000ULL | __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout);
    __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout 
        = ((0xfffffffffff0ffffULL & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout) 
           | ((QData)((IData)((0xfU & __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__idx))) 
              << 0x10U));
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__data 
        = __Vfunc_tb_capability_extension_unit__DOT__shadow_meta__54__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__addr = 0x10U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__53__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__data = 6ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__55__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         119);
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__lam 
        = (0x3fU & (IData)(tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_lam));
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__addr = 0x30000040ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__56__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk7__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__56__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__57__addr 
        = tb_capability_extension_unit__DOT__unnamedblk7__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__57__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__57__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__57__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__59__condition 
        = (1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault)));
    __Vtask_tb_capability_extension_unit__DOT__check__59__name = 
        std::string{"Pre-revoke token passes"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__59__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__59__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__59__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__data 
        = tb_capability_extension_unit__DOT__unnamedblk7__DOT__gen_lam;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__addr = 0x10U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__60__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__data = 0x10ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__addr = 0x20U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__61__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__data = 2ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__62__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         321);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         321);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         321);
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__63__addr 
        = tb_capability_extension_unit__DOT__unnamedblk7__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__63__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__63__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__63__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__65__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__65__name = 
        std::string{"Revoked token faults"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__65__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__65__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__65__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__66__condition 
        = (4U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__66__name = 
        std::string{"Revoked status"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__66__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__66__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__66__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("\n--- Test 8: Fault capture registers ---\n",0);
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__addr = 0x38U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__67__data;
    __Vtask_tb_capability_extension_unit__DOT__check__68__condition 
        = (0ULL != tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info);
    __Vtask_tb_capability_extension_unit__DOT__check__68__name = 
        std::string{"Fault addr captured"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__68__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__68__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__68__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__addr = 0x40U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__69__data;
    __Vtask_tb_capability_extension_unit__DOT__check__70__condition 
        = (0U < (IData)((tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info 
                         >> 4U)));
    __Vtask_tb_capability_extension_unit__DOT__check__70__name = 
        std::string{"Fault count > 0"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__70__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__70__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__70__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("  Fault count: %0#, reason: %0#\n\n--- Test 9: Revocation bitmap readback ---\n",0,
                 32,(IData)((tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info 
                             >> 4U)),4,(0xfU & (IData)(tb_capability_extension_unit__DOT__unnamedblk8__DOT__fault_info)));
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__addr = 0x80U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         98);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         102);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         103);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__data 
        = vlSelfRef.tb_capability_extension_unit__DOT__avmm_readdata;
    tb_capability_extension_unit__DOT__unnamedblk9__DOT__bitmap 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_read__71__data;
    __Vtask_tb_capability_extension_unit__DOT__check__72__condition 
        = (0ULL != tb_capability_extension_unit__DOT__unnamedblk9__DOT__bitmap);
    __Vtask_tb_capability_extension_unit__DOT__check__72__name = 
        std::string{"Bitmap has revoked bits"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__72__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__72__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__72__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    VL_WRITEF_NX("  Revocation bitmap: 0x%016x\n\n--- Test 10: SPDM key provisioning ---\n",0,
                 64,tb_capability_extension_unit__DOT__unnamedblk9__DOT__bitmap);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         360);
    vlSelfRef.tb_capability_extension_unit__DOT__spdm_derived_key = 0x2aU;
    vlSelfRef.tb_capability_extension_unit__DOT__spdm_key_valid = 1U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         363);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         364);
    vlSelfRef.tb_capability_extension_unit__DOT__spdm_key_valid = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         366);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         366);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         366);
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__data = 0x1fULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__addr = 0x10U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__73__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__data = 4ULL;
    __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__addr = 0U;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         86);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_address 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_read = 0U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_writedata 
        = __Vtask_tb_capability_extension_unit__DOT__mmio_write__74__data;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         92);
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         93);
    vlSelfRef.tb_capability_extension_unit__DOT__avmm_write = 0U;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         370);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         370);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         370);
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__lam = 0x2aU;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__addr = 0x30000000ULL;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__addr;
    __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout 
        = ((0x81ffffffffffffffULL & __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout) 
           | ((QData)((IData)(__Vfunc_tb_capability_extension_unit__DOT__with_lam__75__lam)) 
              << 0x39U));
    tb_capability_extension_unit__DOT__unnamedblk10__DOT__test_addr 
        = __Vfunc_tb_capability_extension_unit__DOT__with_lam__75__Vfuncout;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__is_cxl = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__access = 1U;
    __Vtask_tb_capability_extension_unit__DOT__send_request__76__addr 
        = tb_capability_extension_unit__DOT__unnamedblk10__DOT__test_addr;
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         127);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 1U;
    vlSelfRef.tb_capability_extension_unit__DOT__req_addr 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__76__addr;
    vlSelfRef.tb_capability_extension_unit__DOT__req_access_type 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__76__access;
    vlSelfRef.tb_capability_extension_unit__DOT__req_is_cxl 
        = __Vtask_tb_capability_extension_unit__DOT__send_request__76__is_cxl;
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         132);
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__req_ready)))) {
        co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             133);
    }
    co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         134);
    vlSelfRef.tb_capability_extension_unit__DOT__req_valid = 0U;
    while ((1U & (~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__dut__DOT__s1_valid)))) {
        co_await vlSelfRef.__VtrigSched_hef08eefb__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(negedge tb_capability_extension_unit.clk)", 
                                                             "rtl/tb/tb_capability_extension_unit.sv", 
                                                             139);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__78__condition 
        = vlSelfRef.tb_capability_extension_unit__DOT__rsp_fault;
    __Vtask_tb_capability_extension_unit__DOT__check__78__name = 
        std::string{"Null token (LAM XOR SPDM key = 0) faults"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__78__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__78__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__78__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    __Vtask_tb_capability_extension_unit__DOT__check__79__condition 
        = (1U == (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rsp_status));
    __Vtask_tb_capability_extension_unit__DOT__check__79__name = 
        std::string{"Null token status is FAULT"};
    if (__Vtask_tb_capability_extension_unit__DOT__check__79__condition) {
        VL_WRITEF_NX("[PASS] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__79__name));
        tb_capability_extension_unit__DOT__pass_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__pass_count);
    } else {
        VL_WRITEF_NX("[FAIL] %@\n",0,-1,&(__Vtask_tb_capability_extension_unit__DOT__check__79__name));
        tb_capability_extension_unit__DOT__fail_count 
            = ((IData)(1U) + tb_capability_extension_unit__DOT__fail_count);
    }
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    co_await vlSelfRef.__VtrigSched_hef08ee3c__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(posedge tb_capability_extension_unit.clk)", 
                                                         "rtl/tb/tb_capability_extension_unit.sv", 
                                                         382);
    VL_WRITEF_NX("\n=== CEU Testbench Complete ===\n  PASSED: %0d\n  FAILED: %0d\n",0,
                 32,tb_capability_extension_unit__DOT__pass_count,
                 32,tb_capability_extension_unit__DOT__fail_count);
    if (VL_LIKELY((0U == tb_capability_extension_unit__DOT__fail_count))) {
        VL_WRITEF_NX("  ALL TESTS PASSED\n",0);
    } else {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_capability_extension_unit.sv:387: Assertion failed in %Ntb_capability_extension_unit: CEU tests failed\n",0,
                     64,VL_TIME_UNITED_Q(1000),-9,vlSymsp->name());
        VL_STOP_MT("rtl/tb/tb_capability_extension_unit.sv", 387, "");
    }
    VL_FINISH_MT("rtl/tb/tb_capability_extension_unit.sv", 388, "");
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_capability_extension_unit___024root___dump_triggers__act(Vtb_capability_extension_unit___024root* vlSelf);
#endif  // VL_DEBUG

void Vtb_capability_extension_unit___024root___eval_triggers__act(Vtb_capability_extension_unit___024root* vlSelf) {
    (void)vlSelf;  // Prevent unused variable warning
    Vtb_capability_extension_unit__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_capability_extension_unit___024root___eval_triggers__act\n"); );
    auto &vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.__VactTriggered.set(0U, (((IData)(vlSelfRef.tb_capability_extension_unit__DOT__clk) 
                                        & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0))) 
                                       | ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__rst_n)) 
                                          & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__rst_n__0))));
    vlSelfRef.__VactTriggered.set(1U, ((IData)(vlSelfRef.tb_capability_extension_unit__DOT__clk) 
                                       & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0))));
    vlSelfRef.__VactTriggered.set(2U, ((~ (IData)(vlSelfRef.tb_capability_extension_unit__DOT__clk)) 
                                       & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0)));
    vlSelfRef.__VactTriggered.set(3U, vlSelfRef.__VdlySched.awaitingCurrentTime());
    vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__clk__0 
        = vlSelfRef.tb_capability_extension_unit__DOT__clk;
    vlSelfRef.__Vtrigprevexpr___TOP__tb_capability_extension_unit__DOT__rst_n__0 
        = vlSelfRef.tb_capability_extension_unit__DOT__rst_n;
#ifdef VL_DEBUG
    if (VL_UNLIKELY(vlSymsp->_vm_contextp__->debug())) {
        Vtb_capability_extension_unit___024root___dump_triggers__act(vlSelf);
    }
#endif
}
