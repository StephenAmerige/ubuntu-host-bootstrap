#!/usr/bin/env bash
# Verify public command-to-topic help aliases without changing user files.
set -euo pipefail

RepoRoot=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
Help="$RepoRoot/files/zsh/.zshrc.d/00-help.zsh"
Modules=( "$RepoRoot"/files/zsh/.zshrc.d/00-help-*.zsh )
Tmp=$(mktemp -d)
trap 'rm -rf -- "$Tmp"' EXIT

command -v zsh >/dev/null || { echo 'zsh is required' >&2; exit 1; }
for Module in "$Help" "${Modules[@]}"; do
   zsh -n "$Module"
done

# The aliases must resolve directly to a canonical function shipped by
# the repository. Detect stale registrations after a topic is renamed.
zsh -f -c '
   for Module in "$@"; do
      source "$Module" || exit 1
   done
   local Name Target
   for Name in "${(k)_HelpAliases}"; do
      Target=${_HelpAliases[$Name]}
      if ! whence ":help:$Target" >/dev/null 2>&1; then
         print -u2 -r -- "Broken help alias: $Name -> $Target"
         exit 1
      fi
      if [[ $Name == $Target ]]; then
         print -u2 -r -- "Redundant help alias: $Name"
         exit 1
      fi
   done
' zsh-help-audit "$Help" "${Modules[@]}"

HelpList=$(zsh -f -c '
   for Module in "$@"; do source "$Module"; done
   function :help:extra { print -r -- "extra topic"; }
   help -l
' zsh-help-list "$Help" "${Modules[@]}")
grep -Fq 'Available help topics (with command aliases):' <<< "$HelpList"
grep -Fq 'tags (addtag, rmtag, tag)' <<< "$HelpList"
grep -Fq 'directories (d, pop, push, r)' <<< "$HelpList"
grep -Eq '^[[:space:]]+extra$' <<< "$HelpList"
grep -Eq '^[[:space:]]+zupdate$' <<< "$HelpList"

# Every mapped public command must dispatch to its canonical topic.
for Case in 'rmtag:Directory Tags' 'tag:Directory Tags' \
   'addtag:Directory Tags' 'vstart:Python' \
   'push:Directory Stack' 'addpath:Command Paths'; do
   Command=${Case%%:*}
   Expected=${Case#*:}
   Output=$(Z_HELP_QUERY="$Command" zsh -f -c '
      for Module in "$@"; do source "$Module"; done
      help "$Z_HELP_QUERY"
   ' zsh-help-command "$Help" "${Modules[@]}")
   grep -Fq "$Expected" <<< "$Output" || {
      printf 'Incorrect help for %s: expected %s\n' "$Command" "$Expected" >&2
      exit 1
   }
done

# A dedicated function must override a registered command alias.
Output=$(zsh -f -c '
   source "$1"
   source "$2"
   function :help:rmtag { print -r -- "Dedicated rmtag topic"; }
   help rmtag
' zsh-help-direct "$Help" "$RepoRoot/files/zsh/.zshrc.d/00-help-tags.zsh")
[[ $Output == 'Dedicated rmtag topic' ]] || {
   echo 'Dedicated help topic did not take precedence' >&2; exit 1;
}

# Unknown commands and alias chains must still be rejected.
if zsh -f -c '
   source "$1"
   source "$2"
   _HelpAliases[fake]=rmtag
   help fake
' zsh-help-missing "$Help" "$RepoRoot/files/zsh/.zshrc.d/00-help-tags.zsh" \
   > "$Tmp/missing" 2>&1; then
   echo 'Chained alias unexpectedly resolved' >&2; exit 1
fi
grep -Fq 'No help is available for: fake' "$Tmp/missing"

if zsh -f -c 'source "$1"; help unknown-command' zsh-help-unknown "$Help" \
   > "$Tmp/unknown" 2>&1; then
   echo 'Unknown help unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'No help is available for: unknown-command' "$Tmp/unknown"

# Validate the corrected persistence description is actually discoverable.
TagHelp=$(zsh -f -c '
   source "$1"
   source "$2"
   help rmtag
' zsh-help-tags "$Help" "$RepoRoot/files/zsh/.zshrc.d/00-help-tags.zsh")
grep -Fq 'rmtag name' <<< "$TagHelp"
grep -Fq 'persistent' <<< "$TagHelp"
grep -Fq 'a0-tags.zsh' <<< "$TagHelp"

echo 'Zsh help command alias smoke test: PASS'
