#! /bin/bash

echo "Prepare dependencies"

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd $SCRIPT_DIR
source helpers.sh

prepare_python() {
  print_header "Prepare Python..."

  PY_VER=3.12
  PY_VER_FULL=3.12.10
  PY_PKG_FILE=python-$PY_VER_FULL-macos11.pkg
  PY_PKG_DIR=python-$PY_VER_FULL-pkg
  PY_LIB_DIR=python-$PY_VER
  PY_DLL_FILE=libpython$PY_VER.dylib
  PY_DLL_PATH=$PY_LIB_DIR/Python.Framework/Versions/$PY_VER/lib/$PY_DLL_FILE

  echo $PY_VER > python.version

  print_step "Download $PY_PKG_FILE..."
  if [[ -f ${PY_PKG_FILE} ]]; then
    echo "Already there"
  else
    curl https://www.python.org/ftp/python/$PY_VER_FULL/$PY_PKG_FILE -o $PY_PKG_FILE
  fi

  print_step "Unpack $PY_PKG_FILE..."
  if [[ -d $PY_PKG_DIR ]]; then
    echo "Already there"
  else
    pkgutil --expand-full $PY_PKG_FILE $PY_PKG_DIR
  fi

  print_step "Extract lib files..."
  if [[ -d $PY_LIB_DIR ]]; then
    echo "Already there"
  else
    ditto $PY_PKG_DIR/Python_Framework.pkg/Payload $PY_LIB_DIR/Python.Framework
  fi

  print_step "Fix lib install name..."
  # Unpacked framework has a hardcoded install name pointing to unexisted dir
  # /Library/Frameworks/Python.framework/Versions/3.12/Python
  # So dyld fails to locate it in runtime even when CMake links against it fine.
  # We change it to `@rpath/libpython3.12.dylib`
  # When building, cmake automatically adds Python3_LIBRARY_DIRS to RPATH,
  # this makes the app running in dev mode (e.g. from QtCreator or via double-click).
  # When preparing package, qmacdeployqt strips such RPATHs, so we need to add another one
  # pointing to a local bundle directory (see make_package.py), then the release works
  install_name_tool -id "@rpath/$PY_DLL_FILE" $PY_DLL_PATH
  # install_name_tool breaks the signature so add an ad-hoc signature
  codesign --force --sign - $PY_DLL_PATH

  print_step "Copy lib to bundle..."
  BUNDLE_LIB_DIR=../bin/rezonator.app/Contents/Resources/lib
  if [[ ! -d $BUNDLE_LIB_DIR ]]; then
    echo "Create app bundle dir..."
    mkdir -p $BUNDLE_LIB_DIR
  fi

  # No need in dev mode, see the above comment
  # cp $PY_DLL_PATH $BUNDLE_LIB_DIR/$PY_DLL_FILE

  python3 ../release/prepare_python.py

  print_step "Show python binaries arch..."
  echo $BUNDLE_LIB_DIR/$PY_DLL_FILE $(lipo -archs $BUNDLE_LIB_DIR/$PY_DLL_FILE)
  for dll in $BUNDLE_LIB_DIR/python$PY_VER/lib-dynload/*.so; do
    echo "$dll" $(lipo -archs "$dll")
  done
}

prepare_lua()
{
  print_header "Prepare Lua..."

  LUA_VER=5.3.4
  LUA_PKG_FILE=lua-$LUA_VER.tar.gz
  LUA_LIB_DIR=lua-$LUA_VER

  echo $LUA_VER > lua.version

  print_step "Download $LUA_PKG_FILE..."
  if [[ -f ${LUA_PKG_FILE} ]]; then
    echo "Already there"
  else
    curl https://www.lua.org/ftp/$LUA_PKG_FILE -o $LUA_PKG_FILE
  fi

  print_step "Unpack $LUA_PKG_FILE..."
  if [[ -d $LUA_LIB_DIR ]]; then
    echo "Already there"
  else
    tar -zxf $LUA_PKG_FILE
  fi

  print_step "Add CMakeLists.txt"
  cp cmake/$LUA_LIB_DIR/CMakeLists.txt $LUA_LIB_DIR
}

cd libs
prepare_python
prepare_lua

print_done