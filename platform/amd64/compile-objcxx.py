# SPDX-License-Identifier: MIT-0
"""Compile a GNUstep .mm translation unit with exception-safe ivar construction."""
from pathlib import Path
import subprocess
import sys


def compile_objcxx(command, plugin, objcopy):
    output = Path(command[command.index("-o") + 1])
    index = command.index("-c") + 1
    source = Path(command[index]).resolve()
    scan = []
    arguments = iter(command)
    for argument in arguments:
        if argument in ("-o", "-MT", "-MQ", "-MF"):
            next(arguments)
        elif argument not in ("-c", "-MD", "-MMD"):
            scan.append(argument)
    generated = subprocess.check_output([*scan, "-fsyntax-only", "-Xclang", "-load", "-Xclang",
                                         plugin, "-Xclang", "-plugin", "-Xclang", "objcxx-ivars"])
    if generated.strip():
        wrapper = output.with_suffix(".ivars.mm")
        wrapper.write_bytes(b'#include <objc/ivar-construction.hpp>\n#include "' +
                            source.as_posix().encode() + b'"\n' + generated)
        command[index] = str(wrapper)
    subprocess.run(command, check=True)
    subprocess.run([objcopy, "--redefine-sym", "_Unwind_Resume_or_Rethrow=objcxx_resume_or_rethrow",
                    output], check=True)


if __name__ == "__main__":
    compile_objcxx(sys.argv[3:], sys.argv[1], sys.argv[2])
