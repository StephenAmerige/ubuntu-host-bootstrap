#!/usr/bin/env bash
# Exercise the inspection-only nocom utility and its help documentation.
set -euo pipefail

RepoRoot=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
Utils="$RepoRoot/files/zsh/.zshrc.d/04-utils.zsh"
Help="$RepoRoot/files/zsh/.zshrc.d/00-help.zsh"
NocomHelp="$RepoRoot/files/zsh/.zshrc.d/00-help-nocom.zsh"
Temp=$(mktemp -d)
trap 'rm -rf -- "$Temp"' EXIT

command -v zsh >/dev/null || { echo 'zsh is required' >&2; exit 1; }
for Module in "$Utils" "$Help" "$NocomHelp"; do zsh -n "$Module"; done

nocom() {
   zsh -f -c 'source "$1"; shift; nocom "$@"' zsh-nocom "$Utils" "$@"
}

# Pipe input is accepted automatically with a conservative hash default.
Output=$(printf ' # comment\n\t# another\n\n  \n  value=1 # inline\n' | nocom)
[[ $Output == '  value=1 # inline' ]] || {
   echo 'Hash stdin filtering or inline-comment preservation failed' >&2; exit 1
}
Output=$(printf '# comment\nkeep=1\n' | nocom -)
[[ $Output == 'keep=1' ]] || {
   echo 'Explicit stdin operand failed' >&2; exit 1
}

# Basic hash-comment formats, including names without extensions.
for Name in script.sh test.zsh program.py settings.yaml settings.yml \
   config.toml host.conf .env .zshrc .bashrc .gitignore Makefile Dockerfile; do
   printf '  # comment\n  keep # inline\n\n' > "$Temp/$Name"
   Output=$(nocom "$Temp/$Name")
   [[ $Output == '  keep # inline' ]] || {
      printf 'Incorrect hash formatting for %s\n' "$Name" >&2; exit 1
   }
done

# Languages with leading double-slash comments. Block syntax is NOT parsed.
for Name in program.js type.ts type.tsx script.jsx example.go file.rs \
   class.java src.c header.h source.cpp; do
   printf '  // comment\n  x = 1; // inline\n/* block */\n\n' > "$Temp/$Name"
   Output=$(nocom "$Temp/$Name")
   [[ $Output == $'  x = 1; // inline\n/* block */' ]] || {
      printf 'Incorrect slash formatting for %s\n' "$Name" >&2; exit 1
   }
done

for Name in query.sql program.lua; do
   printf '  -- comment\nSELECT 1 -- inline\n\n' > "$Temp/$Name"
   [[ $(nocom "$Temp/$Name") == 'SELECT 1 -- inline' ]] || {
      printf 'Incorrect SQL/Lua formatting for %s\n' "$Name" >&2; exit 1
   }
done

printf '; comment\n # other\nkey=value # inline\n\n' > "$Temp/settings.ini"
[[ $(nocom "$Temp/settings.ini") == 'key=value # inline' ]] || {
   echo 'INI dual-prefix filtering failed' >&2; exit 1
}
printf '%% comment\nvalue %% inline\n\n' > "$Temp/sample.tex"
[[ $(nocom "$Temp/sample.tex") == 'value % inline' ]] || {
   echo 'TeX percent prefix filtering failed' >&2; exit 1
}

# Explicit type override for pipelines (and unknown file extensions).
Output=$(printf '// comment\nconst x = 1; // inline\n' | nocom --type=js)
[[ $Output == 'const x = 1; // inline' ]] || {
   echo 'Explicit JavaScript stdin override failed' >&2; exit 1
}
Output=$(printf '; comment\nx=1\n' | nocom -tini)
[[ $Output == 'x=1' ]] || {
   echo 'Short, attached type option failed' >&2; exit 1
}
printf '// comment\nvalue\n' > "$Temp/unknown.zzz"
[[ $(nocom --type js "$Temp/unknown.zzz") == 'value' ]] || {
   echo 'Explicit file-type override failed' >&2; exit 1
}
printf '# heading\n\nbody\n' > "$Temp/notes.md"
[[ $(nocom "$Temp/notes.md") == $'# heading\nbody' ]] || {
   echo 'Markdown must preserve heading text' >&2; exit 1
}
[[ $(printf '# only text\n\n' | nocom -t none) == '# only text' ]] || {
   echo 'Blank-line-only type failed' >&2; exit 1
}

# Leading-dash filenames and paths with spaces must not be parsed as options.
printf '# comment\nretained\n' > "$Temp/-file.py"
[[ $(nocom -- "$Temp/-file.py") == 'retained' ]] || {
   echo 'Leading-dash file path failed' >&2; exit 1
}
printf '# comment\nretained\n' > "$Temp/name with spaces.py"
[[ $(nocom "$Temp/name with spaces.py") == 'retained' ]] || {
   echo 'Path with spaces failed' >&2; exit 1
}

# Unsupported formats and invalid options reject instead of guessing.
if nocom "$Temp/unknown.zzz" > /dev/null 2>"$Temp/error"; then
   echo 'Unknown extension unexpectedly accepted' >&2; exit 1
fi
grep -Fq 'unknown format' "$Temp/error"
for Args in '-t' '--invalid' '--type=unsupported'; do
   if nocom $Args > /dev/null 2>"$Temp/error"; then
      printf 'Invalid options accepted: %s\n' "$Args" >&2; exit 1
   fi
done
if nocom "$Temp/script.sh" "$Temp/test.zsh" > /dev/null 2>&1; then
   echo 'Multiple files unexpectedly accepted' >&2; exit 1
fi
if nocom "$Temp/missing.py" > /dev/null 2>&1; then
   echo 'Missing file unexpectedly accepted' >&2; exit 1
fi
grep -Fq 'Usage: nocom' <<< "$(nocom --help)"

# Pager is opt-in and uses less, not an automatic consequence of a TTY.
mkdir -p "$Temp/bin"
cat > "$Temp/bin/less" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$NOCOM_PAGER_LOG"
cat
MOCK
chmod +x "$Temp/bin/less"
Output=$(PATH="$Temp/bin:$PATH" NOCOM_PAGER_LOG="$Temp/pager.log" \
   nocom -p "$Temp/script.sh")
[[ $Output == '  keep # inline' ]]
grep -Fxq -- '-FRX' "$Temp/pager.log"

# No source file should be changed by filtering.
[[ $(cat "$Temp/script.sh") == $'  # comment\n  keep # inline' ]]

HelpText=$(zsh -f -c '
   source "$1"; source "$2"; help nocom
' zsh-nocom-help "$Help" "$NocomHelp")
grep -Fq 'Nocom: Comment-Only Line Filter' <<< "$HelpText"
grep -Fq 'nocom [-t TYPE' <<< "$HelpText"
grep -Fq '#SBATCH' <<< "$HelpText"
grep -Fq 'multiline' <<< "$HelpText"

HelpList=$(zsh -f -c '
   source "$1"; source "$2"; help -l
' zsh-nocom-help "$Help" "$NocomHelp")
grep -Eq '^[[:space:]]+nocom$' <<< "$HelpList"

echo 'Zsh nocom filtering and help smoke test: PASS'
