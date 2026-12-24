#!/usr/bin/env python3

import glob
import platform
from helpers import *

bin_x86 = 'bin-x86_64'
out_x86 = 'out/redist/image-x86_64'
bin_arm = 'bin-arm64'
out_arm = 'out/redist/image-arm64'
exe_subdir = 'rezonator.app/Contents/MacOS'


def check_py_lib(dir):
  has_py = False

  print_header(f'Check dir {dir}')
  if not os.path.isdir(dir):
    print_err('Not found')
    return
  exe_dir = f'{dir}/{exe_subdir}'
  exe_path = f'{dir}/{exe_subdir}/rezonator'
  
  printc('TARGET ARCH', Colors.STEP)
  execute(f'lipo -archs {exe_path}')
  
  printc('PYTHON DEP', Colors.STEP)
  py_deps = []
  # Output looks like:
  # @rpath/libpython3.12.dylib (compatibility version 3.12.0, current version 3.12.0)
  for line in execute_get(f'otool -L {exe_path}'):
    if 'python' in line:
      py_dep = line.strip().split(' ')[0]
      py_deps.append(py_dep)
      print(py_dep)
  
  printc('RPATH LIST', Colors.STEP)
  # otool -l bin/rezonator.app/Contents/MacOS/rezonator | grep -A 2 LC_RPATH
  # Output looks like:
  # Load command 33
  #        cmd LC_RPATH
  #    cmdsize 48
  #       path /Users/user/Qt/6.9.3/macos/lib (offset 12)
  show_line = 0
  show_line_max = 2
  rpaths = []
  for line in execute_get(f'otool -l {exe_path}'):
    if show_line > 0:
      if show_line == show_line_max:
        rpath = line.strip().split(' ')[1]
        rpaths.append(rpath)
        print(rpath)
        show_line = 0
        continue
      show_line += 1
      continue
    if 'LC_RPATH' in line:
      show_line = 1
      continue

  printc('FIND LIBPYTHON', Colors.STEP)
  rpath_prefix = '@rpath/'
  for py_dep in py_deps:
    if not py_dep.startswith(rpath_prefix):
      print_err(f'Is not rpath dep: {py_dep}')
      has_py = True
      continue
    py_dep = py_dep[len(rpath_prefix):]
    print(f'Try to find {py_dep}...')
    for rpath in rpaths:
      path = rpath.replace('@executable_path', exe_dir)
      print(f'Look in {path}')
      lib_path = os.path.join(path, py_dep)
      if os.path.isfile(lib_path):
        printc(f'Found in {rpath}', Colors.OKGREEN)
        has_py = True
        break
  if not has_py:
    print_err(f'Python lib not found')


navigate_to_project_dir()
check_py_lib(bin_x86)
check_py_lib(out_x86)
check_py_lib(bin_arm)
check_py_lib(out_arm)