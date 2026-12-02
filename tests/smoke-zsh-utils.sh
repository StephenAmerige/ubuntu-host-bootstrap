#!/usr/bin/env bash
# Verify Zsh text alignment, sorted directory tags, bracketed paste, and Slurm sessions.
set -euo pipefail

RepoRoot=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
Utils="$RepoRoot/files/zsh/.zshrc.d/04-utils.zsh"
Tags="$RepoRoot/files/zsh/.zshrc.d/10-tags.zsh"
Zshrc="$RepoRoot/files/zsh/.zshrc"
Session="$RepoRoot/files/zsh/.zshrc.d/88-session.zsh"
Temp=$(mktemp -d)
trap 'rm -rf -- "$Temp"' EXIT

command -v zsh >/dev/null || { echo 'zsh is required' >&2; exit 1; }
for Source in "$Utils" "$Tags" "$Zshrc" "$Session"; do
   zsh -n "$Source"
done
if grep -Fxq 'unset zle_bracketed_paste' "$Zshrc"; then
   echo 'bracketed paste must not be explicitly unset' >&2
   exit 1
fi

align() {
   zsh -f -c 'source "$1"; shift; :Z:align "$@"' zsh-align "$Utils" "$@"
}

Input=$'a|one\nlong|two\nunchanged'
Expected=$'a     one\nlong  two\nunchanged'
[[ $(printf '%s\n' "$Input" | align) == "$Expected" ]] || {
   echo 'default delimiter-removing alignment failed' >&2; exit 1;
}

Expected=$'a    | one\nlong | two\nunchanged'
[[ $(printf '%s\n' "$Input" | align -k) == "$Expected" ]] || {
   echo 'preserved-delimiter alignment failed' >&2; exit 1;
}
[[ $(printf '%s\n' "$Input" | align --keep-delimiter) == "$Expected" ]] || {
   echo 'long preserve option failed' >&2; exit 1;
}

# Dot is regex syntax, but the delimiter must be treated literally.
Expected=$'a    . one\nlong . two'
[[ $(printf 'a.one\nlong.two\n' | align --delimiter='.' -k) == "$Expected" ]] || {
   echo 'literal punctuation delimiter failed' >&2; exit 1;
}
Expected=$'a    :: b :: c\nlong :: x :: z'
[[ $(printf 'a::b::c\nlong::x::z\n' | align -d:: --keep-delimiter) == "$Expected" ]] || {
   echo 'multiple literal delimiters failed' >&2; exit 1;
}

if printf 'a|b\n' | align -d '' >/dev/null 2>&1; then
   echo 'empty delimiter unexpectedly accepted' >&2; exit 1;
fi
if printf 'a|b\n' | align --unknown >/dev/null 2>&1; then
   echo 'unknown option unexpectedly accepted' >&2; exit 1;
fi

mkdir -p "$Temp/home/.zshrc.d" "$Temp/alpha" "$Temp/beta"
Listing=$(HOME="$Temp/home" zsh -f -c '
   source "$1"
   source "$2"
   tag beta "$3"
   tag alpha "$4"
   tag
' zsh-tags "$Utils" "$Tags" "$Temp/beta" "$Temp/alpha")
TagFile="$Temp/home/.zshrc.d/a0-tags.zsh"
[[ $(wc -l < "$TagFile") -eq 2 ]]
[[ $(sed -n '1p' "$TagFile") == "tag -s alpha $Temp/alpha" ]]
[[ $(sed -n '2p' "$TagFile") == "tag -s beta $Temp/beta" ]]
[[ $Listing == $'alpha  '*$'\nbeta   '* ]] || {
   printf 'Unexpected tag listing:\n%s\n' "$Listing" >&2; exit 1;
}


# Existing stored definitions must be replaced when a tag is redefined.
# A longer, similarly named tag must remain untouched.
HOME="$Temp/home" zsh -f -c '
   source "$1"
   source "$2"
   tag alpha "$3"
   tag alphabet "$4"
' zsh-tags "$Utils" "$Tags" "$Temp/beta" "$Temp/alpha"
[[ $(wc -l < "$TagFile") -eq 3 ]]
[[ $(sed -n '1p' "$TagFile") == "tag -s alpha $Temp/beta" ]]
[[ $(sed -n '2p' "$TagFile") == "tag -s alphabet $Temp/alpha" ]]
[[ $(sed -n '3p' "$TagFile") == "tag -s beta $Temp/beta" ]]

# Historical versions left duplicate entries behind. Removal must delete
# every exact record without deleting names that share a prefix.
printf 'tag -s beta %s\n' "$Temp/alpha" >> "$TagFile"
HOME="$Temp/home" zsh -f -c '
   source "$1"
   source "$2"
   source "$HOME/.zshrc.d/a0-tags.zsh"
   [[ -n ${beta-} ]]
   rmtag beta
   [[ -z ${beta-} ]]
   rmtag alpha
   [[ -z ${alpha-} ]]
' zsh-tags "$Utils" "$Tags"
[[ $(wc -l < "$TagFile") -eq 1 ]]
[[ $(cat "$TagFile") == "tag -s alphabet $Temp/alpha" ]]

# Removing a nonexistent tag should not create a tag file or fail.
mkdir -p "$Temp/empty-tags-home/.zshrc.d"
HOME="$Temp/empty-tags-home" zsh -f -c '
   source "$1"
   rmtag nonexistent
' zsh-tags "$Tags"
[[ ! -e "$Temp/empty-tags-home/.zshrc.d/a0-tags.zsh" ]]

# Capture srun arguments without contacting a scheduler.
mkdir -p "$Temp/bin"
cat > "$Temp/bin/srun" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" > "$SESSION_CAPTURE"
EOF
chmod +x "$Temp/bin/srun"

PATH="$Temp/bin:$PATH" SESSION_CAPTURE="$Temp/session-args" zsh -f -c '
   source "$1"
   typeset -g _SessionAccount=test_project
   typeset -g _SessionPartition=development
   typeset -g _SessionShell=$(whence -p zsh)
   export ZSH_TIMER=parent
   unset _SessionQOS
   for Setting in unset no empty yes; do
      case $Setting in
      unset) unset _SessionDisableGlobalRcs;;
      empty) _SessionDisableGlobalRcs="";;
      *) _SessionDisableGlobalRcs=$Setting;;
      esac
      :session xs >/dev/null || exit 1
      local -a Expected=(
         --pty --account=test_project --nodes=1 --ntasks=1
         --cpus-per-task=1 --mem=2G --time=02:00:00
         --partition=development env ZSH_TIMER=slurm "$_SessionShell" -i
      )
      [[ $Setting == yes ]] && Expected+=(-d)
      if [[ $(<"$SESSION_CAPTURE") != "$(print -rl -- "${Expected[@]}")" ]]; then
         print -u2 -- "Unexpected srun arguments for $Setting"
         exit 1
      fi
      [[ $ZSH_TIMER == parent ]] || exit 1
   done
   # QoS is optional, independent of partition and global startup settings.
   _SessionDisableGlobalRcs=no
   for QosSetting in unset empty short custom_qos; do
      case $QosSetting in
      unset) unset _SessionQOS;;
      empty) _SessionQOS="";;
      *) _SessionQOS=$QosSetting;;
      esac
      for PartitionSetting in development empty; do
         case $PartitionSetting in
         empty) _SessionPartition="";;
         *) _SessionPartition=$PartitionSetting;;
         esac
         :session s -t 1 >/dev/null || exit 1
         local -a Expected=(
            --pty --account=test_project --nodes=1 --ntasks=1
            --cpus-per-task=2 --mem=4G --time=01:00:00
         )
         [[ $PartitionSetting == development ]] && Expected+=(--partition=development)
         case $QosSetting in
         unset|empty) ;;
         *) Expected+=("--qos=$QosSetting");;
         esac
         Expected+=(env ZSH_TIMER=slurm "$_SessionShell" -i)
         if [[ $(<"$SESSION_CAPTURE") != "$(print -rl -- "${Expected[@]}")" ]]; then
            print -u2 -- "Unexpected srun arguments for QoS=$QosSetting partition=$PartitionSetting"
            exit 1
         fi
         [[ $ZSH_TIMER == parent ]] || exit 1
      done
   done

   # Explicit partition/QoS with restricted startup (site-neutral values).
   _SessionPartition=sample_partition
   _SessionQOS=sample_qos
   _SessionDisableGlobalRcs=yes
   :session s -t 1 >/dev/null || exit 1
   Expected=(
      --pty --account=test_project --nodes=1 --ntasks=1
      --cpus-per-task=2 --mem=4G --time=01:00:00
      --partition=sample_partition --qos=sample_qos env ZSH_TIMER=slurm "$_SessionShell" -i -d
   )
   [[ $(<"$SESSION_CAPTURE") == "$(print -rl -- "${Expected[@]}")" ]] || exit 1

   rm -f -- "$SESSION_CAPTURE"
   _SessionDisableGlobalRcs=invalid
   :session xs >/dev/null 2>&1
   [[ $? == 2 && ! -e $SESSION_CAPTURE ]] || exit 1
' zsh-session "$Session"

echo 'Zsh alignment, tags, bracketed-paste and session smoke test: PASS'
