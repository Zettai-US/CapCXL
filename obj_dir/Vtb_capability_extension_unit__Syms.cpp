// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Symbol table implementation internals

#include "Vtb_capability_extension_unit__pch.h"
#include "Vtb_capability_extension_unit.h"
#include "Vtb_capability_extension_unit___024root.h"

// FUNCTIONS
Vtb_capability_extension_unit__Syms::~Vtb_capability_extension_unit__Syms()
{
}

Vtb_capability_extension_unit__Syms::Vtb_capability_extension_unit__Syms(VerilatedContext* contextp, const char* namep, Vtb_capability_extension_unit* modelp)
    : VerilatedSyms{contextp}
    // Setup internal state of the Syms class
    , __Vm_modelp{modelp}
    // Setup module instances
    , TOP{this, namep}
{
        // Check resources
        Verilated::stackCheck(1116);
    // Configure time unit / time precision
    _vm_contextp__->timeunit(-9);
    _vm_contextp__->timeprecision(-12);
    // Setup each module's pointers to their submodules
    // Setup each module's pointer back to symbol table (for public functions)
    TOP.__Vconfigure(true);
    // Setup scopes
    __Vscope_tb_capability_extension_unit.configure(this, name(), "tb_capability_extension_unit", "tb_capability_extension_unit", -9, VerilatedScope::SCOPE_OTHER);
}
