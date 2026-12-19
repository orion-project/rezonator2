#! /bin/bash

echo "Prepare dependencies"

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd $SCRIPT_DIR
source helpers.sh

prepare_python() {
  print_header "Prepare Python..."

  PY_VER=3.12.10
  PY_PKG_FILE=python-$PY_VER-macos11.pkg
  PY_PKG_DIR=python-$PY_VER-pkg
  PY_LIB_DIR=python-$PY_VER

  echo "Download $PY_PKG_FILE..."
  if [[ -f ${PY_PKG_FILE} ]]; then
    echo "Already there"
  else
    curl https://www.python.org/ftp/python/$PY_VER/$PY_PKG_FILE -o $PY_PKG_FILE
  fi

  echo "Unpack $PY_PKG_FILE..."
  if [[ -d $PY_PKG_DIR ]]; then
    echo "Already there"F
  else
    pkgutil --expand-full $PY_PKG_FILE $PY_PKG_DIR
  fi

  echo "Extract lib files..."
  if [[ -d $PY_LIB_DIR ]]; then
    echo "Already there"
  else
    ditto $PY_PKG_DIR/Python_Framework.pkg/Payload $PY_LIB_DIR/Python.Framework
  fi
}

prepare_lua()
{
  print_header "Prepare Lua..."

  LUA_VER=5.3.4
  LUA_PKG_FILE=lua-$LUA_VER.tar.gz
  LUA_LIB_DIR=lua-$LUA_VER

  echo "Download $LUA_PKG_FILE..."
  if [[ -f ${LUA_PKG_FILE} ]]; then
    echo "Already there"
  else
    curl https://www.lua.org/ftp/$LUA_PKG_FILE -o $LUA_PKG_FILE
  fi

  echo "Unpack $LUA_PKG_FILE..."
  if [[ -d $LUA_LIB_DIR ]]; then
    echo "Already there"
  else
    tar -zxf $LUA_PKG_FILE
  fi

  echo "Add CMakeLists.txt"
  cp cmake/$LUA_LIB_DIR/CMakeLists.txt $LUA_LIB_DIR
}

cd libs
prepare_python
prepare_lua

print_done