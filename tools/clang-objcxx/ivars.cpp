// SPDX-License-Identifier: MIT-0
#include <clang/AST/ASTConsumer.h>
#include <clang/AST/ASTContext.h>
#include <clang/AST/DeclCXX.h>
#include <clang/AST/DeclObjC.h>
#include <clang/AST/RecordLayout.h>
#include <clang/Frontend/CompilerInstance.h>
#include <clang/Frontend/FrontendPluginRegistry.h>
#include <llvm/Support/raw_ostream.h>

namespace {
class Ivars : public clang::ASTConsumer {
  void HandleTranslationUnit(clang::ASTContext &context) override {
    auto &out = llvm::outs();
    for (auto *decl : context.getTranslationUnitDecl()->decls()) {
      auto *impl = llvm::dyn_cast<clang::ObjCImplementationDecl>(decl);
      if (!impl) continue;
      auto *interface = impl->getClassInterface();
      auto alignment = context.getASTObjCInterfaceLayout(interface).getAlignment().getQuantity();
      out << "@implementation " << interface->getName() << " (ObjcxxIvarLayout)\n"
          << "+ (size_t)__objcxxInstanceAlignment { return " << alignment << "; }\n";
      if (impl->init_begin() != impl->init_end()) {
        out << "- (void)__objcxxConstructIvars {\n  bool complete = false;\n";
        unsigned index = 0;
        for (auto *init : impl->inits()) {
          out << "  objcxx_detail::ivar_guard guard" << index++
              << "(self->" << init->getAnyMember()->getName() << ", complete);\n";
        }
        out << "  complete = true;\n}\n";
      }
      out << "@end\n";
    }
  }
};

class IvarAction : public clang::PluginASTAction {
  bool ParseArgs(const clang::CompilerInstance &, const std::vector<std::string> &) override {
    return true;
  }
  std::unique_ptr<clang::ASTConsumer> CreateASTConsumer(clang::CompilerInstance &, llvm::StringRef) override {
    return std::make_unique<Ivars>();
  }
};
}
static clang::FrontendPluginRegistry::Add<IvarAction> action("objcxx-ivars", "Emit exception-safe ivar construction");
