
#!/usr/bin/env python3

import argparse
import glob
import platform
from helpers import *
from prepare_python import prepare_python_lib, PY_VER

parser = argparse.ArgumentParser()
parser.add_argument("arch", help="target architecture x86|arm|def")
args = parser.parse_args()

target_arch = None
if args.arch == 'x86':
  target_arch = 'x86_64'
elif args.arch == 'arm':
  target_arch = 'arm64'
elif args.arch == 'def':
  target_arch = platform.machine()
if not target_arch:
  print_err('Target arch it not specified. Use x86|arm|def')
  exit(1)

# when run with -v, *deployqt returns 1 and prints long help message,
# so don't print stdout and don't check return code
check_qt_path(cmd = 'macdeployqt -v', print_stdout = False, check_return_code = False)

navigate_to_project_dir()

version_str = get_file_text(os.path.join('release', 'version.txt'))
printc(f'Create redistributable package version {version_str} for {target_arch}', Colors.BOLD)

package_name = PROJECT_NAME + '-' + version_str

create_dir_if_none(OUT_DIR)
os.chdir(OUT_DIR)
create_dir_if_none(REDIST_DIR)
os.chdir(REDIST_DIR)
remove_dir('Assistant.app')

print_header('Copy application bundle...')

app_image_dir = f'image-{target_arch}'
remove_dir(app_image_dir)
app_image = f'{app_image_dir}/{PROJECT_EXE}'

# Assistant, QCH and QHC help files are already in the bundle dir
# This is done during help compilation (see help/make.sh)
shutil.copytree(f'../../bin-{target_arch}/{PROJECT_EXE}', app_image)

print_header('Run macdeployqt...')
execute('macdeployqt ' + app_image + ' -appstore-compliant')

print_header('Copy project files...')
shutil.copytree('../../bin/examples', app_image + '/Contents/MacOS/examples')
shutil.copytree('../../bin/templates', app_image + '/Contents/MacOS/templates')
shutil.copytree('../../bin/test_files', app_image + '/Contents/MacOS/test_files')
copy_file('../help/rezonator.qch', app_image + '/Contents/MacOS')
copy_file('../help/rezonator.qhc', app_image + '/Contents/MacOS')

prepare_python_lib(app_image_dir)

print_header('Processing Assistant...')
shutil.copytree(find_qt_dir() + '/Assistant.app', 'Assistant.app')
execute('macdeployqt Assistant.app -appstore-compliant')

print_header('Patching Assistant...')
# `macdeployqt` (at least in Qt 5.10) doesn't add this RPATH to assistant exe, 
# and as a result when packed to rezonator.app bundle it can't find libraries
assistant_exe = 'Assistant.app/Contents/MacOS/Assistant'
execute(f'install_name_tool -add_rpath @loader_path/../Frameworks {assistant_exe}')
execute(f'install_name_tool -delete_rpath @loader_path/../../../../lib {assistant_exe}')
print_header('Copy Assistant files to bundle...')
copy_file(assistant_exe, app_image + '/Contents/MacOS', target_fn='assistant')
execute(f'chmod +x {app_image}/Contents/MacOS/assistant')
copy_dir('Assistant.app/Contents/Frameworks/QtHelp.framework', app_image + '/Contents/Frameworks/QtHelp.framework')
copy_dir('Assistant.app/Contents/Frameworks/QtSql.framework', app_image + '/Contents/Frameworks/QtSql.framework')
make_dir(app_image + '/Contents/PlugIns/sqldrivers')
copy_file('Assistant.app/Contents/PlugIns/sqldrivers/libqsqlite.dylib', app_image + '/Contents/PlugIns/sqldrivers')

print_header('Clean some excessive files...')
remove_files_in_dir(app_image + '/Contents/PlugIns/sqldrivers', [
  'libqsqlmysql.dylib', 'libqsqlpsql.dylib'])
remove_files_in_dir(app_image + '/Contents/PlugIns/imageformats', [
  'libqico.dylib', 'libqtga.dylib', 'libqtiff.dylib', 'libqwbmp.dylib', 'libqwebp.dylib'])

print_header(f'Thinning Mach-O binaries to {target_arch}...')
for root, dirs, files in os.walk(app_image):
  for file_name in files:
    file_path = os.path.join(root, file_name)
    # Inside framework dirs (e.g. QtCore.framework/QtCore) the top-level entry is a symlink.
    # Skip symlinks, the real binary is under Version/A.
    if os.path.islink(file_path):
      continue
    file_archs = get_macos_archs(file_path)
    if len(file_archs) < 2:
      # Skip files that are not fat binaries
      continue
    if target_arch in file_archs:
      # `lipo -thin` should write a temp file and then atomicaly replace the original.
      # Then file permissions (such as +x on executables) are preserved cleanly.
      print(f'{file_path}')
      tmp_path = file_path + '.thin'
      execute(f'lipo -thin {target_arch} {file_path} -output {tmp_path}')
      os.replace(tmp_path, file_path)

# Required on Apple Silicon (arm64) otherwise macOS kills the process on launch, harmless on Intel (x86_64)
print_header('Ad-hoc sign application bundle...')
for root, dirs, files in os.walk(app_image + 'f/Contents/Resources/lib/python{PY_VER}'):
  for file_name in files:
    if file_name.endswith(('.so', '.dylib')):
      file_path = os.path.join(root, file_name)
      print(f'Signing {file_path}')
      execute(f'codesign --force --sign - {file_path}')
      execute(f'codesign --verify --strict {file_path}')
print(f'Signing {app_image}')
execute(f'codesign --force --deep --sign - {app_image}')
execute(f'codesign --verify --deep --strict {app_image}')

def verify_arch(file_path):
  if not os.path.isfile(file_path):
    print_err(f'File not found: {file_path}') 
    return False
  file_archs = get_macos_archs(file_path)
  if not file_archs: 
    # This file is not a binary
    return True
  if target_arch not in file_archs:
    print_err(f'{file_path} {file_archs} (FAIL)')
    return False
  print(f'{file_path} {file_archs} (OK)')
  return True

print_header('Verify binaries arch...')
arch_ok = True
for root, dirs, files in os.walk(app_image):
  for file_name in files:
    file_path = os.path.join(root, file_name)
    if os.path.islink(file_path):
      continue
    arch_ok = arch_ok and verify_arch(file_path)
if not arch_ok:
  print_err(f'Some binaries are not for target arch {target_arch}')
  exit(1)

print_header('Pack application bundle to dmg...')
os.chdir('..')
installer_img = 'installer.dmg'
installer_volume = f'/Volumes/{PROJECT_NAME}'
if not os.path.isfile(installer_img):
  if os.environ.get('CI'):
    # TODO: Use a reproducible tool (create-dmg or appdmg) in CI to generate the background and /Applications symlink
    print('CI detected: creating compressed DMG directly...')
    execute(f'hdiutil create -volname {PROJECT_NAME} -srcfolder {REDIST_DIR}/{app_image_dir} -ov -format UDZO {package_name}-{target_arch}.dmg')
    exit(0)

  print('Installer dmg does not exist, creating...')
  # Can't use package_name as volname because then it needs to be recreated and adjusted every release
  execute(f'hdiutil create {installer_img} -size 400m -format UDRW -ov -volname {PROJECT_NAME} -fs HFS+ -srcfolder {REDIST_DIR}/{app_image_dir}')
  execute(f'hdiutil attach {installer_img}')
  execute('sleep 1')
  execute(f'open {installer_volume}/')
  execute(f'ln -s /Applications {installer_volume}/Applications')
  copy_file(f'../img/install_macos.png', installer_volume, '.bg.png')
  printc('\nInstaller created', Colors.OKGREEN)
  print('It should be already mounted and opened now, configure its visual appearance, then unmount and rerun this command')
  print('Note: use Cmd+J to show a folder setup window')
  print('Note: use Cmd+Shift+. to show hidden files and select background picture')
  print('')
  exit(0)
else:
  print('Installer dmg found, updating content...')

execute(f'hdiutil attach {installer_img}')
execute('sleep 1')
remove_dir(f'{installer_volume}/{PROJECT_EXE}')
shutil.copytree(f'{REDIST_DIR}/{app_image}', f'{installer_volume}/{PROJECT_EXE}')
execute(f'hdiutil detach {installer_volume}/')
execute('sleep 1')

print('Compressing...')
execute(f'hdiutil convert {installer_img} -ov -format UDZO -o {package_name}-{target_arch}.dmg')

print('\nPackage created: {}'.format(package_name))
printc('Done\n', Colors.OKGREEN)
