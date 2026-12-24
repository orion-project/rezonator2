#
# Helper functionality for reZonator scripts
#

STYLE_BOLD="1"
COLOR_HEADER="\033[$STYLE_BOLD;95m"
COLOR_STEP="\033[35m"
COLOR_OKBLUE="\033[94m"
COLOR_OKGREEN="\033[92m"
COLOR_WARNING="\033[93m"
COLOR_FAIL="\033[91m"
COLOR_BOLD="\033[1m"
COLOR_UNDERLINE="\033[4m"
COLOR_RESET="\033[0m"


print_header() {
  echo
  echo -e "${COLOR_HEADER}$1${COLOR_RESET}"
}


print_step() {
  echo
  echo -e "${COLOR_STEP}$1${COLOR_RESET}"
}


print_warn() {
  echo
  echo -e "${COLOR_WARNING}$1${COLOR_RESET}"
}


exit_if_fail() {
  if [ "${?}" != "0" ]; then exit 1; fi
}


create_dir_if_none() {
  print_header "Create '$1' dir if none..."
  if [ ! -d $1 ]; then
    mkdir $1
  else
    echo "Already there"
  fi
  exit_if_fail
}


print_done() {
  echo
  echo -e "${COLOR_OKGREEN}Done${COLOR_RESET}"
  echo
}
