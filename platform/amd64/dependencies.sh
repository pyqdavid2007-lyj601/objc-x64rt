#!/usr/bin/env bash
# SPDX-License-Identifier: MIT-0
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p deps
dependency() {
    local name=$1 directory=$2 sha=$3 url=$4
    local archive="deps/$name.${5:-tar.gz}"
    if [[ ! -f $archive ]]; then
        if [[ -n ${OBJC_DOWNLOAD_CACHE:-} && -f $OBJC_DOWNLOAD_CACHE/${archive##*/} ]]; then
            cp "$OBJC_DOWNLOAD_CACHE/${archive##*/}" "$archive.part"
        else
            curl -fLsS --retry 2 "$url" -o "$archive.part"
        fi
        echo "$sha  $archive.part" | sha256sum -c -
        mv "$archive.part" "$archive"
    fi
    echo "$sha  $archive" | sha256sum -c -
    if [[ ! -d deps/$directory ]]; then
        local stage
        stage=$(mktemp -d deps/unpack-XXXXXX)
        tar -xf "$archive" -C "$stage"
        mv "$stage/$directory" deps/
        rmdir "$stage"
    fi
}
dependency libunwind-21.1.8 libunwind-21.1.8.src 03e8adc6c3bdde657dcaedc94886ea70d1f7d551d622fcd8a36a8300e5c36cbc \
    https://github.com/llvm/llvm-project/releases/download/llvmorg-21.1.8/libunwind-21.1.8.src.tar.xz tar.xz
dependency libcxxabi-21.1.8 libcxxabi-21.1.8.src 709c9a63bde1e36a80d8675becc38073b85f0fa1b4111e34542b885c9e1239da \
    https://github.com/llvm/llvm-project/releases/download/llvmorg-21.1.8/libcxxabi-21.1.8.src.tar.xz tar.xz
dependency libcxx-21.1.8 libcxx-21.1.8.src 6422a58a5c29b7f4fda224cfdc07842be8a208a61301bbba7a219116e3351809 \
    https://github.com/llvm/llvm-project/releases/download/llvmorg-21.1.8/libcxx-21.1.8.src.tar.xz tar.xz
dependency mbedtls mbedtls-mbedtls-3.6.4 722a1d9af69f5ec5a5b728de93cdf90aad4355deac2842862ea924ec0e5c4a97 \
    https://codeload.github.com/Mbed-TLS/mbedtls/tar.gz/refs/tags/mbedtls-3.6.4
stb=d9d1bb37d2ea313eb8a734452b178b2c27bbb951
dependency stb-sprintf "stb_sprintf-$stb" 7104893cc7f9de5661cdab63e935413bf2426b6f679b2e9c1a459624a99c647b \
    "https://codeload.github.com/nothings/stb_sprintf/tar.gz/$stb"
case "${LIBC:-musl}" in
    musl)
        dependency musl musl-1.2.5 a9a118bbe84d8764da0ea0d28b3ab3fae8477fc7e4085d90102b8596fc7c75e4 \
            https://musl.libc.org/releases/musl-1.2.5.tar.gz
        m=deps/musl-1.2.5
        mkdir -p headers/bits
        header=headers/bits/alltypes.h
        sed -f "$m/tools/mkalltypes.sed" "$m/arch/x86_64/bits/alltypes.h.in" \
            "$m/include/alltypes.h.in" > "$header.tmp"
        if cmp -s "$header.tmp" "$header"; then rm "$header.tmp"; else mv "$header.tmp" "$header"; fi
        ;;
    mlibc) source "$here/build-mlibc.sh" ;;
    *) echo "Unknown LIBC: $LIBC" >&2; exit 2 ;;
esac
