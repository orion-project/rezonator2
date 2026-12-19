#! /bin/bash

echo "Build release"

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd $SCRIPT_DIR/..
source helpers.sh

PY_VER=3.12
PY_VER_FULL=3.12.10
PY_ROOT=$(pwd)/libs/python-$PY_VER_FULL/Python.Framework/Versions/$PY_VER
echo "PY_ROOT=$PY_ROOT"

#  -DCMAKE_TOOLCHAIN_FILE=$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake \
#  -DCVPKG_MANIFEST_MODE=OFF \

cmake -S . -B build0 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH=$HOME/Qt/6.9.3/macos \
  -DPython3_ROOT_DIR=$PY_ROOT \
  -DPython3_INCLUDE_DIR=$PY_ROOT/include/python$PY_VER \
  -DPython3_LIBRARY=$PY_ROOT/lib/libpython$PY_VER.dylib

cmake --build build0 --config Release --parallel
