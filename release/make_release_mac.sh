#! /bin/bash

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd $SCRIPT_DIR/..
source helpers.sh

#TARGET_ARCH="x86_64;arm64"
TARGET_ARCH="x86_64"
#TARGET_ARCH="arm64"

print_header "Build release for $TARGET_ARCH"

# Qt5 libs do not support arm64
#QT_ROOT=$HOME/Qt/5.15.2/clang_64
QT_ROOT=$HOME/Qt/6.9.3/macos

CMAKE_OSX_SYSROOT=$(xcrun --show-sdk-path)

cmake -S . -B build-$TARGET_ARCH -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH=$QT_ROOT \
  -DCMAKE_OSX_SYSROOT=$CMAKE_OSX_SYSROOT \
  -DCMAKE_OSX_ARCHITECTURES=$TARGET_ARCH \
  -DZ_BIN_DIR_SUFFIX=$TARGET_ARCH

cmake --build build-$TARGET_ARCH --config Release --parallel

lipo -archs bin-$TARGET_ARCH/rezonator.app/Contents/MacOS/rezonator

otool -l bin-$TARGET_ARCH/rezonator.app/Contents/MacOS/rezonator | grep -A 4 LC_BUILD_VERSION
