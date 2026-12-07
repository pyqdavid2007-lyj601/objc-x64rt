// SPDX-License-Identifier: MIT-0
#include "clang/AST/ASTConsumer.h"
#include "clang/Frontend/CompilerInstance.h"
#include "clang/Frontend/FrontendPluginRegistry.h"

namespace {
class SubscriptingAction : public clang::PluginASTAction {
  ActionType getActionType() override { return AddBeforeMainAction; }

  bool ParseArgs(const clang::CompilerInstance &,
                 const std::vector<std::string> &) override {
    return true;
  }

  std::unique_ptr<clang::ASTConsumer>
  CreateASTConsumer(clang::CompilerInstance &compiler, llvm::StringRef) override {
    auto &options = compiler.getLangOpts();
    if (options.ObjC && options.ObjCRuntime.getKind() == clang::ObjCRuntime::GCC)
      options.ObjCSubscriptingLegacyRuntime = true;
    return std::make_unique<clang::ASTConsumer>();
  }
};
}

static clang::FrontendPluginRegistry::Add<SubscriptingAction>
    registration("objcsubscripting", "Enable object subscripts with the GCC runtime");
