# SPDX-License-Identifier: MIT-0
rev=595359fb4813485a6959def04c06f87dc71dc6f6
frigg=b0dbea66bc19f7c5546f0039a3be842feb02678c
cxx=a6b351e0ab3e74e5789b01fa1447e4cd62373da7
dependency "mlibc-$rev" "mlibc-$rev" b4ca9e0818289760423600456a86f3d7ccd7cf04e07fb8685f6ded24ba99f6bc \
    "https://codeload.github.com/managarm/mlibc/tar.gz/$rev"
dependency frigg "frigg-$frigg" 10cbee1dab6e7b0a1ca8d6d59d9eeffab1ed3cf6b0031551fd63a6861cc07a41 \
    "https://codeload.github.com/managarm/frigg/tar.gz/$frigg"
dependency freestnd-cxx-hdrs "freestanding-cxx-hdrs-gnu-$cxx" dc4a44daef5d50a6f9aea0cb7bd2164c208f159d273c51f3ff8334b5bd65ef95 \
    "https://codeload.github.com/osdev0/freestnd-cxx-hdrs/tar.gz/$cxx"

m="deps/mlibc-$rev"
out=mlibc
config="$out/config-$rev"
mkdir -p "$out/libc-objects"
meson setup --cross-file "$here/mlibc.cross" -Dheaders_only=true -Ddefault_library=static \
    --prefix=/usr "$config" "$m"
meson install --no-rebuild -C "$config" --destdir "$PWD/$out/sysroot" > "$out/install.log"

flags=(-target x86_64-unknown-none-elf -std=gnu++23 -D_GNU_SOURCE -O2
    -ffreestanding -fno-builtin -fno-exceptions -fno-rtti -fno-stack-protector
    -fno-pic -mno-red-zone -ffunction-sections -fdata-sections -nostdinc
    -DFRG_HAVE_LIBC -D__MLIBC_BUILDING_MLIBC -DMLIBC_STATIC_BUILD
    "-I$config" "-I$m/options/internal/include" "-I$m/options/internal/x86_64-include"
    "-I$m/options/rtld/include" "-I$m/options/rtld/x86_64" "-I$m/options/ansi/include"
    "-I$m/options/posix/include" "-I$m/sysdeps/demo/include" "-Ideps/frigg-$frigg/include"
    -isystem "deps/freestanding-cxx-hdrs-gnu-$cxx/x86_64/include"
    -isystem "$out/sysroot/usr/include" -isystem "$(clang -print-resource-dir)/include")
objects=()
for unit in internal/generic/essential ansi/generic/string ansi/generic/time \
            ansi/generic/stdlib internal/generic/strings posix/generic/posix_string; do
    obj="$out/libc-objects/${unit##*/}.o"
    clang++ "${flags[@]}" -c "$m/options/$unit.cpp" -o "$obj"
    # Only keep the stateless APIs below; timezone/allocator constructors need a hosted CRT.
    llvm-objcopy --remove-section='.init_array*' --remove-section='.fini_array*' "$obj"
    objects+=("$obj")
done
roots=()
for symbol in memcpy memmove memset memcmp memchr strlen strnlen strcmp strncmp strstr strchr \
              timegm gmtime_r abs __gnu_strerror_r; do
    roots+=(-u "$symbol")
done
ld.lld -m elf_x86_64 -r --gc-sections "${roots[@]}" "${objects[@]}" -o "$out/mlibc-guest.o"
unresolved=$(llvm-nm -u "$out/mlibc-guest.o")
if [[ -n "$unresolved" ]]; then
    echo "mlibc guest subset has unresolved references: $unresolved" >&2
    exit 1
fi
