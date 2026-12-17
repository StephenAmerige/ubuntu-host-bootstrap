#!/usr/bin/env bash
# Exercise per-worktree, explicitly opted-in Python environment restoration.
set -euo pipefail

RepoRoot=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
Module="$RepoRoot/files/zsh/.zshrc.d/80-python-env.zsh"
DirStack="$RepoRoot/files/zsh/.zshrc.d/03-dirstack.zsh"
Temp=$(mktemp -d)
trap 'rm -rf -- "$Temp"' EXIT
command -v zsh >/dev/null || { echo 'zsh required for worktree tests' >&2; exit 1; }
zsh -n "$Module"

make_venv() {
   local Name=$1
   mkdir -p "$Temp/venvs/$Name/bin"
   cat > "$Temp/venvs/$Name/bin/activate" <<EOF
function deactivate {
   unset VIRTUAL_ENV
   unfunction deactivate
}
export VIRTUAL_ENV='$Temp/venvs/$Name'
EOF
}
for Name in alpha beta first second; do make_venv "$Name"; done
mkdir -p "$Temp/conda/beta/conda-meta" "$Temp/work/alpha/src" \
   "$Temp/work/beta/subdir" "$Temp/work/unregistered" \
   "$Temp/one/common" "$Temp/two/common" "$Temp/work/parent/child"
for Repo in "$Temp/work/alpha" "$Temp/work/beta" "$Temp/work/unregistered" \
   "$Temp/one/common" "$Temp/two/common" "$Temp/work/parent" \
   "$Temp/work/parent/child"; do
   git -C "$Repo" init -q
done

cat > "$Temp/check.zsh" <<'TEST'
source "$1" || exit 1
source "$2" || exit 1
typeset -ga VENV_DIRS=( "$3/venvs" )
typeset -ga CONDA_DIRS=( "$3/conda" )
Root=$3

function fail { print -u2 -r -- "FAIL: $*"; exit 1; }
function d { :; } # suppress stack listing from push/pop wrappers

# Minimal Conda shell function: exercises activation and full unwind.
function conda {
   case $1 in
   activate)
      export CONDA_PREFIX=$2
      export CONDA_DEFAULT_ENV=${2:t}
      export CONDA_SHLVL=1
      ;;
   deactivate)
      unset CONDA_PREFIX CONDA_DEFAULT_ENV
      export CONDA_SHLVL=0
      ;;
   *) return 1 ;;
   esac
}

cd "$Root/work/alpha" || fail "cd alpha"
[[ -z ${VIRTUAL_ENV-} ]] || fail "First visit must not autoactivate"
vstart || fail "Explicit vstart alpha"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Alpha venv not active"
[[ ${__PythonEnvWorktreeType[$PWD]-} == venv ]] || fail "Alpha mapping missing"

cd "$Root/work/unregistered"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Unregistered repo changed env"
cd "$Root/work/beta"
vstart --conda || fail "Explicit vstart Conda beta"
[[ $CONDA_PREFIX == "$Root/conda/beta" && -z ${VIRTUAL_ENV-} ]] ||
   fail "Conda beta not active"
cd "$Root/work/alpha/src"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" && -z ${CONDA_PREFIX-} ]] ||
   fail "Conda-to-venv restore"
cd "$Root/work/beta"
[[ $CONDA_PREFIX == "$Root/conda/beta" && -z ${VIRTUAL_ENV-} ]] ||
   fail "venv-to-Conda restore"

# The original directory-stack wrappers must also trigger restoration.
cd "$Root/work/alpha"
push "$Root/work/beta" >/dev/null || fail "push beta"
[[ $CONDA_PREFIX == "$Root/conda/beta" ]] || fail "push restored wrong env"
r >/dev/null || fail "rotate stack"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "r restored wrong env"
pop >/dev/null || fail "pop stack"
[[ $CONDA_PREFIX == "$Root/conda/beta" ]] || fail "pop restored wrong env"

# vstop FROM A SUBDIRECTORY forgets ONLY its containing Git worktree.
cd "$Root/work/beta/subdir"
vstop || fail "vstop in beta subdir"
[[ -z ${CONDA_PREFIX-}${VIRTUAL_ENV-} ]] || fail "vstop failed to deactivate"
[[ -z ${__PythonEnvWorktreeType[$Root/work/beta]-} ]] ||
   fail "vstop in subdir retained beta association"
[[ ${__PythonEnvWorktreeType[$Root/work/alpha]-} == venv ]] ||
   fail "vstop in beta erased alpha association"
cd "$Root/work/alpha"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Alpha was not restored"
cd "$Root/work/beta"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Stopped beta restored"
vstart --venv || fail "Explicit vstart should re-register beta"
[[ $VIRTUAL_ENV == "$Root/venvs/beta" ]] || fail "Beta venv not active"

# Missing remembered activation script must leave the current env alone.
cd "$Root/work/alpha"
mv "$Root/venvs/beta/bin/activate" "$Root/venvs/beta/bin/activate.off"
cd "$Root/work/beta"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Missing target changed env"
mv "$Root/venvs/beta/bin/activate.off" "$Root/venvs/beta/bin/activate"
cd "$Root/work/alpha"
cd "$Root/work/beta"
[[ $VIRTUAL_ENV == "$Root/venvs/beta" ]] || fail "Restoration did not retry"

# Failing vstart is not registered.
cd "$Root/work/unregistered"
if vstart --venv missing >/dev/null 2>&1; then fail "Unknown venv activated"; fi
[[ -z ${__PythonEnvWorktreeType[$Root/work/unregistered]-} ]] ||
   fail "Failed vstart registered worktree"

# Distinct worktrees with the SAME basename must retain separate choices.
cd "$Root/one/common"
vstart --venv first || fail "vstart first"
cd "$Root/two/common"
vstart --venv second || fail "vstart second"
cd "$Root/one/common"
[[ $VIRTUAL_ENV == "$Root/venvs/first" ]] || fail "First common repo selection"
cd "$Root/two/common"
[[ $VIRTUAL_ENV == "$Root/venvs/second" ]] || fail "Second common repo selection"

# Nested Git repository (like a submodule) has its own mapping.
cd "$Root/work/parent"
vstart first || fail "Parent selection"
cd "$Root/work/parent/child"
vstart second || fail "Child selection"
cd "$Root/work/parent"
[[ $VIRTUAL_ENV == "$Root/venvs/first" ]] || fail "Parent restoration"
cd "$Root/work/parent/child"
[[ $VIRTUAL_ENV == "$Root/venvs/second" ]] || fail "Child restoration"

# vstop outside Git must not forget any worktree.
cd "$Root"
vstop || fail "vstop outside Git"
cd "$Root/work/alpha"
[[ $VIRTUAL_ENV == "$Root/venvs/alpha" ]] || fail "Outside vstop erased alpha"

# Re-sourcing should preserve mapping and avoid duplicate hook entries.
source "$1" || fail "Reload environment module"
integer count=0
for Hook in "${chpwd_functions[@]}"; do
   [[ $Hook == :python-env:chpwd ]] && count=$(( count+1 ))
done
[[ $count -eq 1 ]] || fail "Duplicate chpwd hook"
TEST

zsh -f "$Temp/check.zsh" "$Module" "$DirStack" "$Temp"

# New shell has no registered selections and does not autoactivate.
zsh -f -c '
   source "$1"
   cd "$2"
   [[ -z ${VIRTUAL_ENV-} && ${#__PythonEnvWorktreeType} -eq 0 ]]
' fresh-shell "$Module" "$Temp/work/alpha"

echo 'Zsh worktree Python environment restore smoke test: PASS'
