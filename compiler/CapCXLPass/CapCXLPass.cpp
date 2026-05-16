// SPDX-License-Identifier: MIT
#include "llvm/ADT/SmallVector.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/DataLayout.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/InstIterator.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/Module.h"
#include "llvm/IR/PassManager.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Passes/PassPlugin.h"
#include "llvm/Support/Casting.h"
#include "llvm/Support/Compiler.h"

using namespace llvm;

namespace {

class CapCXLFunctionPass : public PassInfoMixin<CapCXLFunctionPass> {
public:
  PreservedAnalyses run(Function &F, FunctionAnalysisManager &) {
    if (F.isDeclaration() || F.getName().starts_with("__capcxl_"))
      return PreservedAnalyses::all();

    Module &M = *F.getParent();
    const DataLayout &DL = M.getDataLayout();
    LLVMContext &Ctx = M.getContext();
    Type *VoidTy = Type::getVoidTy(Ctx);
    Type *Int32Ty = Type::getInt32Ty(Ctx);
    Type *SizeTy = DL.getIntPtrType(Ctx);
    Type *PtrTy = PointerType::getUnqual(Ctx);

    FunctionCallee InitFn =
        M.getOrInsertFunction("__capcxl_runtime_init", Int32Ty);
    FunctionCallee RegisterFn =
        M.getOrInsertFunction("__capcxl_register_region", PtrTy, PtrTy, SizeTy,
                              Int32Ty);
    FunctionCallee RevokeFn =
        M.getOrInsertFunction("__capcxl_revoke_region", VoidTy, PtrTy);
    FunctionCallee StripFn =
        M.getOrInsertFunction("__capcxl_strip_pointer", PtrTy, PtrTy);
    FunctionCallee ReallocFn =
        M.getOrInsertFunction("__capcxl_realloc", PtrTy, PtrTy, SizeTy);

    bool Changed = false;

    if (F.getName() == "main" && !F.empty()) {
      IRBuilder<> B(&*F.getEntryBlock().getFirstInsertionPt());
      B.CreateCall(InitFn);
      Changed = true;
    }

    SmallVector<CallInst *, 64> Calls;
    for (Instruction &I : instructions(F)) {
      if (auto *CI = dyn_cast<CallInst>(&I))
        Calls.push_back(CI);
    }

    for (CallInst *CI : Calls) {
      Function *Callee = CI->getCalledFunction();
      if (!Callee)
        continue;

      StringRef Name = Callee->getName();
      if (Name.starts_with("__capcxl_"))
        continue;

      if (isMalloc(Name) && CI->arg_size() >= 1) {
        instrumentAlloc(CI, CI->getArgOperand(0), RegisterFn, DL, 0x3);
        Changed = true;
        continue;
      }

      if (isCalloc(Name) && CI->arg_size() >= 2) {
        IRBuilder<> B(CI);
        Value *N = widenToSize(B, CI->getArgOperand(0), SizeTy);
        Value *S = widenToSize(B, CI->getArgOperand(1), SizeTy);
        Value *Total = B.CreateMul(N, S, "capcxl.calloc.size");
        instrumentAlloc(CI, Total, RegisterFn, DL, 0x3);
        Changed = true;
        continue;
      }

      if (isAlignedAlloc(Name) && CI->arg_size() >= 2) {
        instrumentAlloc(CI, CI->getArgOperand(1), RegisterFn, DL, 0x3);
        Changed = true;
        continue;
      }

      if (isMmap(Name) && CI->arg_size() >= 2) {
        instrumentAlloc(CI, CI->getArgOperand(1), RegisterFn, DL, 0x3);
        Changed = true;
        continue;
      }

      if (isOperatorNew(Name) && CI->arg_size() >= 1) {
        instrumentAlloc(CI, CI->getArgOperand(0), RegisterFn, DL, 0x3);
        Changed = true;
        continue;
      }

      if (isRealloc(Name) && CI->arg_size() >= 2) {
        IRBuilder<> B(CI);
        Value *Ptr = castPointer(B, CI->getArgOperand(0), PtrTy);
        Value *Size = widenToSize(B, CI->getArgOperand(1), SizeTy);
        CallInst *Wrapped =
            B.CreateCall(ReallocFn, {Ptr, Size}, "capcxl.realloc");
        Value *Result = castPointer(B, Wrapped, CI->getType());
        CI->replaceAllUsesWith(Result);
        CI->eraseFromParent();
        Changed = true;
        continue;
      }

      if ((isFree(Name) || isOperatorDelete(Name)) && CI->arg_size() >= 1) {
        stripAndRevokeArg(CI, 0, RevokeFn, StripFn);
        Changed = true;
        continue;
      }

      if (isMunmapLike(Name) && CI->arg_size() >= 1) {
        stripAndRevokeArg(CI, 0, RevokeFn, StripFn);
        Changed = true;
        continue;
      }

      if (isPointerControlCall(Name) && CI->arg_size() >= 1) {
        stripArg(CI, 0, StripFn);
        Changed = true;
        continue;
      }

      if (isBufferIoCall(Name) && CI->arg_size() >= 2) {
        stripArg(CI, 1, StripFn);
        Changed = true;
        continue;
      }
    }

    return Changed ? PreservedAnalyses::none() : PreservedAnalyses::all();
  }

private:
  static bool isMalloc(StringRef Name) {
    return Name == "malloc" || Name == "__libc_malloc";
  }

  static bool isCalloc(StringRef Name) {
    return Name == "calloc" || Name == "__libc_calloc";
  }

  static bool isAlignedAlloc(StringRef Name) {
    return Name == "aligned_alloc" || Name == "valloc" ||
           Name == "pvalloc";
  }

  static bool isRealloc(StringRef Name) {
    return Name == "realloc" || Name == "__libc_realloc";
  }

  static bool isFree(StringRef Name) {
    return Name == "free" || Name == "__libc_free";
  }

  static bool isMmap(StringRef Name) {
    return Name == "mmap" || Name == "mmap64";
  }

  static bool isMunmapLike(StringRef Name) {
    return Name == "munmap";
  }

  static bool isPointerControlCall(StringRef Name) {
    return Name == "mprotect" || Name == "madvise" || Name == "msync" ||
           Name == "mlock" || Name == "munlock";
  }

  static bool isBufferIoCall(StringRef Name) {
    return Name == "read" || Name == "write" || Name == "pread" ||
           Name == "pwrite" || Name == "recv" || Name == "send";
  }

  static bool isOperatorNew(StringRef Name) {
    return Name.starts_with("_Znwm") || Name.starts_with("_Znam") ||
           Name.starts_with("_Znwj") || Name.starts_with("_Znaj");
  }

  static bool isOperatorDelete(StringRef Name) {
    return Name.starts_with("_ZdlPv") || Name.starts_with("_ZdaPv");
  }

  static Value *widenToSize(IRBuilder<> &B, Value *V, Type *SizeTy) {
    if (V->getType() == SizeTy)
      return V;
    if (V->getType()->isIntegerTy())
      return B.CreateZExtOrTrunc(V, SizeTy);
    return B.CreatePtrToInt(V, SizeTy);
  }

  static Value *castPointer(IRBuilder<> &B, Value *V, Type *PtrTy) {
    if (V->getType() == PtrTy)
      return V;
    return B.CreateBitCast(V, PtrTy);
  }

  static void instrumentAlloc(CallInst *CI, Value *SizeArg,
                              FunctionCallee RegisterFn,
                              const DataLayout &DL, uint32_t Perms) {
    if (!CI->getType()->isPointerTy())
      return;

    LLVMContext &Ctx = CI->getContext();
    Type *PtrTy = PointerType::getUnqual(Ctx);
    Type *SizeTy = DL.getIntPtrType(Ctx);
    Type *Int32Ty = Type::getInt32Ty(Ctx);

    Instruction *InsertBefore = CI->getNextNode();
    if (!InsertBefore)
      return;

    IRBuilder<> B(InsertBefore);
    Value *RawPtr = castPointer(B, CI, PtrTy);
    Value *Size = widenToSize(B, SizeArg, SizeTy);
    Value *PermVal = ConstantInt::get(Int32Ty, Perms);
    CallInst *Reg =
        B.CreateCall(RegisterFn, {RawPtr, Size, PermVal}, "capcxl.ptr");
    Value *TypedReg = castPointer(B, Reg, CI->getType());

    CI->replaceUsesWithIf(TypedReg, [Reg](Use &U) {
      return U.getUser() != Reg;
    });
  }

  static void stripArg(CallInst *CI, unsigned ArgNo, FunctionCallee StripFn) {
    if (ArgNo >= CI->arg_size() || !CI->getArgOperand(ArgNo)->getType()->isPointerTy())
      return;

    IRBuilder<> B(CI);
    Type *PtrTy = PointerType::getUnqual(CI->getContext());
    Value *Arg = castPointer(B, CI->getArgOperand(ArgNo), PtrTy);
    CallInst *Raw = B.CreateCall(StripFn, {Arg}, "capcxl.raw");
    Value *TypedRaw = castPointer(B, Raw, CI->getArgOperand(ArgNo)->getType());
    CI->setArgOperand(ArgNo, TypedRaw);
  }

  static void stripAndRevokeArg(CallInst *CI, unsigned ArgNo,
                                FunctionCallee RevokeFn,
                                FunctionCallee StripFn) {
    if (ArgNo >= CI->arg_size() || !CI->getArgOperand(ArgNo)->getType()->isPointerTy())
      return;

    IRBuilder<> B(CI);
    Type *PtrTy = PointerType::getUnqual(CI->getContext());
    Value *Arg = castPointer(B, CI->getArgOperand(ArgNo), PtrTy);
    B.CreateCall(RevokeFn, {Arg});
    CallInst *Raw = B.CreateCall(StripFn, {Arg}, "capcxl.raw");
    Value *TypedRaw = castPointer(B, Raw, CI->getArgOperand(ArgNo)->getType());
    CI->setArgOperand(ArgNo, TypedRaw);
  }
};

} // namespace

extern "C" LLVM_ATTRIBUTE_WEAK __attribute__((visibility("default")))
PassPluginLibraryInfo llvmGetPassPluginInfo() {
  return {LLVM_PLUGIN_API_VERSION, "CapCXLPass", LLVM_VERSION_STRING,
          [](PassBuilder &PB) {
            PB.registerPipelineParsingCallback(
                [](StringRef Name, FunctionPassManager &FPM,
                   ArrayRef<PassBuilder::PipelineElement>) {
                  if (Name == "capcxl") {
                    FPM.addPass(CapCXLFunctionPass());
                    return true;
                  }
                  return false;
                });

            PB.registerOptimizerLastEPCallback(
                [](ModulePassManager &MPM, OptimizationLevel,
                   ThinOrFullLTOPhase) {
                  MPM.addPass(createModuleToFunctionPassAdaptor(
                      CapCXLFunctionPass()));
                });
          }};
}
