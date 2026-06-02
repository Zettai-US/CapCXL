// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Model implementation (design independent parts)

#include "Vtb_capability_extension_unit__pch.h"

//============================================================
// Constructors

Vtb_capability_extension_unit::Vtb_capability_extension_unit(VerilatedContext* _vcontextp__, const char* _vcname__)
    : VerilatedModel{*_vcontextp__}
    , vlSymsp{new Vtb_capability_extension_unit__Syms(contextp(), _vcname__, this)}
    , rootp{&(vlSymsp->TOP)}
{
    // Register model with the context
    contextp()->addModel(this);
}

Vtb_capability_extension_unit::Vtb_capability_extension_unit(const char* _vcname__)
    : Vtb_capability_extension_unit(Verilated::threadContextp(), _vcname__)
{
}

//============================================================
// Destructor

Vtb_capability_extension_unit::~Vtb_capability_extension_unit() {
    delete vlSymsp;
}

//============================================================
// Evaluation function

#ifdef VL_DEBUG
void Vtb_capability_extension_unit___024root___eval_debug_assertions(Vtb_capability_extension_unit___024root* vlSelf);
#endif  // VL_DEBUG
void Vtb_capability_extension_unit___024root___eval_static(Vtb_capability_extension_unit___024root* vlSelf);
void Vtb_capability_extension_unit___024root___eval_initial(Vtb_capability_extension_unit___024root* vlSelf);
void Vtb_capability_extension_unit___024root___eval_settle(Vtb_capability_extension_unit___024root* vlSelf);
void Vtb_capability_extension_unit___024root___eval(Vtb_capability_extension_unit___024root* vlSelf);

void Vtb_capability_extension_unit::eval_step() {
    VL_DEBUG_IF(VL_DBG_MSGF("+++++TOP Evaluate Vtb_capability_extension_unit::eval_step\n"); );
#ifdef VL_DEBUG
    // Debug assertions
    Vtb_capability_extension_unit___024root___eval_debug_assertions(&(vlSymsp->TOP));
#endif  // VL_DEBUG
    vlSymsp->__Vm_deleter.deleteAll();
    if (VL_UNLIKELY(!vlSymsp->__Vm_didInit)) {
        vlSymsp->__Vm_didInit = true;
        VL_DEBUG_IF(VL_DBG_MSGF("+ Initial\n"););
        Vtb_capability_extension_unit___024root___eval_static(&(vlSymsp->TOP));
        Vtb_capability_extension_unit___024root___eval_initial(&(vlSymsp->TOP));
        Vtb_capability_extension_unit___024root___eval_settle(&(vlSymsp->TOP));
    }
    VL_DEBUG_IF(VL_DBG_MSGF("+ Eval\n"););
    Vtb_capability_extension_unit___024root___eval(&(vlSymsp->TOP));
    // Evaluate cleanup
    Verilated::endOfEval(vlSymsp->__Vm_evalMsgQp);
}

//============================================================
// Events and timing
bool Vtb_capability_extension_unit::eventsPending() { return !vlSymsp->TOP.__VdlySched.empty(); }

uint64_t Vtb_capability_extension_unit::nextTimeSlot() { return vlSymsp->TOP.__VdlySched.nextTimeSlot(); }

//============================================================
// Utilities

const char* Vtb_capability_extension_unit::name() const {
    return vlSymsp->name();
}

//============================================================
// Invoke final blocks

void Vtb_capability_extension_unit___024root___eval_final(Vtb_capability_extension_unit___024root* vlSelf);

VL_ATTR_COLD void Vtb_capability_extension_unit::final() {
    Vtb_capability_extension_unit___024root___eval_final(&(vlSymsp->TOP));
}

//============================================================
// Implementations of abstract methods from VerilatedModel

const char* Vtb_capability_extension_unit::hierName() const { return vlSymsp->name(); }
const char* Vtb_capability_extension_unit::modelName() const { return "Vtb_capability_extension_unit"; }
unsigned Vtb_capability_extension_unit::threads() const { return 1; }
void Vtb_capability_extension_unit::prepareClone() const { contextp()->prepareClone(); }
void Vtb_capability_extension_unit::atClone() const {
    contextp()->threadPoolpOnClone();
}
