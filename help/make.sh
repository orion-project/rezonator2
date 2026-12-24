#! /bin/bash

echo "Build application help files"

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd ${SCRIPT_DIR}/..
source helpers.sh

print_header "Check platform..."
if [ "$(uname)" == "Darwin" ]; then IS_MACOS=1 ; else IS_LINUX=1 ; fi
if [ ${IS_LINUX} ]; then echo "Platform is Linux" ; fi
if [ ${IS_MACOS} ]; then echo "Platform is MacOS" ; fi


print_header "Check Qt path..."
QMAKE_VER="$(qmake -v)"
if [[ -z ${QMAKE_VER} ]]; then
  echo
  echo -e "${COLOR_FAIL}ERROR: Qt is not found in PATH.${COLOR_RESET}"
  echo "Find Qt installation and update your PATH like:"
  if [ ${IS_LINUX} ]; then
    echo -e "${COLOR_BOLD}export PATH=/home/user/Qt/5.15.2/gcc_64/bin:\$PATH${COLOR_RESET}"
  else
    echo -e "${COLOR_BOLD}export PATH=/Users/user/Qt/5.15.2/clang_64/bin:\$PATH${COLOR_RESET}"

    # TODO: Fix help files generation or get rid of Assistant
    # Assistant from Qt 6.9.3 is unable to open QCH-file created by qhelpgenerator from Qt 6.9.3 (!)
    # so we still use Qt 5.15.2 for preparing help files locally.
    # But CI has only one Qt installation and it would produce an invalid help file.
    # So CI uses prebuilt commited QCH and QHC files from the `/help` directory.

    # Since 2.2.0 we use Qt 6.9.3 and there qhelpgenerator is in different path than Assistant
    #echo -e "${COLOR_BOLD}export PATH=/Users/user/Qt/6.9.3/macos/bin:\$PATH${COLOR_RESET}"
    #echo -e "${COLOR_BOLD}export PATH=/Users/user/Qt/6.9.3/macos/libexec:\$PATH${COLOR_RESET}"
  fi
  echo "and run this script again."
  echo
  exit
fi

set -e

QMAKE_DIR="$(dirname $(which qmake))"
echo "${QMAKE_VER}"
echo "QMake dir: ${QMAKE_DIR}"

HELP_TOOL=qhelpgenerator
${HELP_TOOL} -v

SOURCE_DIR=./help
TARGET_DIR=./out/help
if [ ${IS_MACOS} ]; then
  BIN_DIR=./bin/rezonator.app/Contents/MacOS
else
  BIN_DIR=./bin
fi


build_help_files() {
  print_header "Building html files..."
  python3 -m sphinx -b qthelp ${SOURCE_DIR} ${TARGET_DIR}

  print_header "Building qt-help files..."
  cp ${SOURCE_DIR}/rezonator.qhcp ${TARGET_DIR}
  ${HELP_TOOL} ${TARGET_DIR}/rezonator.qhcp

  print_header "Copy built help files to bin dir..."
  cp ${TARGET_DIR}/rezonator.qch ${BIN_DIR}
  cp ${TARGET_DIR}/rezonator.qhc ${BIN_DIR}
}


prepare_assistant() {
  print_header "Checking Assistant app..."
  if [ ${IS_MACOS} ]; then
    ASSISTANT_SOURCE=${QMAKE_DIR}/Assistant.app/Contents/MacOS/Assistant
  else
    ASSISTANT_SOURCE=${QMAKE_DIR}/assistant
  fi
  echo "Source Assistant path is ${ASSISTANT_SOURCE}"

  ASSISTANT_TARGET=${BIN_DIR}/assistant
  echo "Target Assistant path is ${ASSISTANT_TARGET}"
  if [ -f ${ASSISTANT_TARGET} ]; then
    echo "Already there"
    return
  fi

  echo "Copy Assistant app to bin dir..."
  cp ${ASSISTANT_SOURCE} ${ASSISTANT_TARGET}

  echo "Modify Assistant's RPATH to make it runnable on dev system outside of Qt Creator..."
  if [ ${IS_MACOS} ]; then
    #
    # TODO: there could be several RPATH items, but we need only one:
    # RPATH=/Users/user/Projects/rezonator/bin/rezonator.app/Contents/Resources/lib
    # /Users/user/Qt/6.9.3/macos/lib
    # /User/user/Projects/rezonator/libs/python-3.12/Python.Framework/Versions/3.12/lib
    #
    # TODO: we use Qt5 for building help (see comment above in "Check Qt path" section)
    # It is not correct to add Qt6's RPATH to Qt5's assistant
    #
    print_warn "Skipped until TODOs fixed"
    return

    # There are two LC_RPATH sections in rezonator exe and only one has absolute path
    # example of line: "         path /Users/user/Qt/5.10.0/clang_64/lib (offset 12)"
    # the first `sed` removes the "path" word, the second one removes "(offset 12)" part
    REZONATOR_RPATH="$(otool -l ${BIN_DIR}/rezonator | grep 'path /' | sed -e 's/path//' | sed -e 's/(.*)//')"
    REZONATOR_RPATH=${REZONATOR_RPATH// /} # <-- remove all spaces
    echo "RPATH=${REZONATOR_RPATH}"
    install_name_tool -add_rpath ${REZONATOR_RPATH} ${ASSISTANT_TARGET}
  else
    # Example of line: "  RPATH                /home/user/Qt/5.10.0/gcc_64/lib"
    REZONATOR_RPATH="$(objdump -x ${BIN_DIR}/rezonator | grep RPATH | sed -e 's/^\s*RPATH\s*//')"
    echo "RPATH=${REZONATOR_RPATH}"
    if [[ -z "$REZONATOR_RPATH" ]]; then
      REZONATOR_RPATH="$(objdump -x ${BIN_DIR}/rezonator | grep RUNPATH | sed -e 's/^\s*RUNPATH\s*//')"
      echo "RUNPATH=${REZONATOR_RPATH}"
    fi
    if [[ -z "$REZONATOR_RPATH" ]]; then
      echo "Can not extract RPATH from rezonator exe, unable to run Assistant"
    else
      # sudo apt install patchelf
      # Even with `--force-rpath` it sets not `RPATH` but `RUNPATH`, but it's works anyway
      patchelf --force-rpath --set-rpath "${REZONATOR_RPATH}" ${ASSISTANT_TARGET}
    fi
  fi
}


run_assistant() {
  print_header "Running Assistant..."

  if [ ${IS_MACOS} ]; then
    print_warn "Skipped until TODOs fixed"
    return
  fi

  ${ASSISTANT_TARGET} -collectionFile ${BIN_DIR}/rezonator.qhc -style fusion
}


build_help_files

if [ -z "${CI}" ]; then
  prepare_assistant
  run_assistant
fi

print_done
