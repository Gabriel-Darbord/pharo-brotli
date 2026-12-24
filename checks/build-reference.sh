#!/usr/bin/env bash
# Gets google/brotli at the version that this repository is checked against, and builds
# the command, and a library that also reads the dictionaries of RFC 9841.
#
#     checks/build-reference.sh DIRECTORY

set -euo pipefail
version=v1.2.1
commit=db24a98aed38a16de78cc05ca15cdd8dc2a0d92d
mkdir -p "$1"
cd "$1"

git clone --quiet --depth 1 --branch "$version" https://github.com/google/brotli.git source
test "$(git -C source rev-parse HEAD)" = "$commit"

cc=${CC:-cc}
$cc -O2 -I source/c/include source/c/common/*.c source/c/dec/*.c source/c/enc/*.c source/c/tools/brotli.c \
  -lm -o brotli
$cc -O2 -shared -fPIC -DBROTLI_EXPERIMENTAL -DBROTLI_SHARED_COMPILATION -I source/c/include \
  source/c/common/*.c source/c/dec/*.c source/c/enc/*.c -lm -o libbrotli-experimental.so
./brotli --version
