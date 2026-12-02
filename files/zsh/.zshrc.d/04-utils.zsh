########################################################################
#
# 04-utils.zsh
#
# Helpers shared by repository-managed Zsh modules.
# Internal functions use the :Z: namespace.
#
########################################################################

# Align stdin against a literal delimiter (default: |).
# Normally delimiters are replaced with spacing; -k preserves them.
# Lines without a delimiter are left unchanged.
#
# Usage: :Z:align [-d DELIMITER|--delimiter DELIMITER]
#                 [-k|--keep-delimiter]
function :Z:align
{
   emulate -L zsh

   local Delimiter='|'
   local -i KeepDelimiter=0

   while (( $# )); do
      case $1 in
      -d|--delimiter)
         if (( $# < 2 )); then
            print -u2 -r -- ':Z:align: missing delimiter value'
            return 2
         fi
         Delimiter=$2
         shift 2
         ;;
      -d?*)
         Delimiter=${1#-d}
         shift
         ;;
      --delimiter=*)
         Delimiter=${1#*=}
         shift
         ;;
      -k|--keep-delimiter)
         KeepDelimiter=1
         shift
         ;;
      -h|--help)
         print -r -- 'Usage: :Z:align [-d DELIMITER|--delimiter DELIMITER] [-k|--keep-delimiter]'
         return 0
         ;;
      --)
         shift
         break
         ;;
      *)
         print -u2 -r -- ":Z:align: unknown option: $1"
         return 2
         ;;
      esac
   done

   if (( $# )); then
      print -u2 -r -- ':Z:align: positional arguments are not supported; pipe text to stdin'
      return 2
   fi
   if [[ -z $Delimiter || $Delimiter == *$'\n'* ]]; then
      print -u2 -r -- ':Z:align: delimiter must be nonempty and single-line'
      return 2
   fi

   # Pass the separator via the environment instead of awk -v: awk -v
   # interprets backslash escapes and would change literal delimiters.
   # All occurrences participate in alignment (not only the first one).
   command env LC_ALL=C Z_ALIGN_DELIMITER="$Delimiter" \
      Z_ALIGN_KEEP="$KeepDelimiter" awk '
      BEGIN {
         delimiter = ENVIRON["Z_ALIGN_DELIMITER"]
         keep = ENVIRON["Z_ALIGN_KEEP"] == "1"
      }
      {
         raw[NR] = $0
         remaining = $0
         column = 1
         while ((position = index(remaining, delimiter)) > 0) {
            value = substr(remaining, 1, position - 1)
            field[NR, column] = value
            if (length(value) > width[column]) width[column] = length(value)
            remaining = substr(remaining, position + length(delimiter))
            ++column
         }
         field[NR, column] = remaining
         count[NR] = column
      }
      END {
         for (row = 1; row <= NR; ++row) {
            if (count[row] == 1) { print raw[row]; continue }
            output = ""
            for (column = 1; column < count[row]; ++column) {
               value = field[row, column]
               spaces = width[column] - length(value)
               output = output value sprintf("%*s", spaces, "") \
                  (keep ? " " delimiter " " : "  ")
            }
            output = output field[row, count[row]]
            sub(/[[:blank:]]+$/, "", output)
            print output
         }
      }'
}

########################################################################
# :Z:nocom:filter <first-prefix> <second-prefix> <file-or->
#
# Inspection-only, line-oriented filtering. Compare comment prefixes
# literally after leading whitespace and keep the rest of each line.
# Environment variables avoid awk -v interpreting backslash escapes.
########################################################################

function :Z:nocom:filter
{
   emulate -L zsh

   local First=$1 Second=$2 Input=$3

   command env LC_ALL=C NOCOM_FIRST="$First" NOCOM_SECOND="$Second" awk '
      BEGIN {
         first = ENVIRON["NOCOM_FIRST"]
         second = ENVIRON["NOCOM_SECOND"]
      }
      /^[[:space:]]*$/ { next }
      {
         content = $0
         sub(/^[[:space:]]*/, "", content)
         if (first != "" && substr(content, 1, length(first)) == first) next
         if (second != "" && substr(content, 1, length(second)) == second) next
         print
      }' "$Input"
}


########################################################################
# nocom [-t TYPE|--type TYPE] [-p|--pager] [file|-]
#
# Remove empty and full-line comment lines from a viewing stream.
# Detect syntax from supported file extensions or default to hash
# comments for stdin; use -t to override type detection.
#
# This is NOT a parser or source rewriting tool: heredocs, multiline
# strings, directives, and block comments may be misinterpreted.
########################################################################

function nocom
{
   emulate -L zsh
   setopt pipefail

   local Type='' File='-' Input='-'
   local First='' Second=''
   local -i Pager=0

   while (( $# )); do
      case $1 in
      -t|--type)
         if (( $# < 2 )); then
            print -u2 -r -- 'nocom: missing type after -t/--type'
            return 2
         fi
         Type=$2
         shift 2
         ;;
      -t?*)
         Type=${1#-t}
         shift
         ;;
      --type=*)
         Type=${1#*=}
         shift
         ;;
      -p|--pager)
         Pager=1
         shift
         ;;
      -h|--help)
         print -r -- 'Usage: nocom [-t TYPE|--type TYPE] [-p|--pager] [file|-]'
         print -r -- 'See: help nocom'
         return 0
         ;;
      --)
         shift
         break
         ;;
      -)
         break
         ;;
      -*)
         print -u2 -r -- "nocom: unknown option: $1"
         return 2
         ;;
      *)
         break
         ;;
      esac
   done

   if (( $# > 1 )); then
      print -u2 -r -- 'Usage: nocom [-t TYPE|--type TYPE] [-p|--pager] [file|-]'
      return 2
   fi
   (( $# == 0 )) || File=$1

   if [[ $File == - ]]; then
      if [[ -t 0 ]]; then
         print -u2 -r -- 'nocom: provide a file or pipe input to stdin'
         return 2
      fi
   else
      if [[ ! -f $File || ! -r $File ]]; then
         print -u2 -r -- "nocom: cannot read regular file: $File"
         return 1
      fi
      # An absolute pathname avoids treating filenames beginning with '-'
      # as options to awk.
      Input=${File:A}
   fi

   if [[ -z $Type ]]; then
      if [[ $File == - ]]; then
         Type=hash
      else
         Type=${File:t:l}
      fi
   fi

   case ${Type:l} in
   hash|sh|bash|zsh|py|python|yaml|yml|toml|env|conf|\
   *.sh|*.bash|*.zsh|*.py|*.yaml|*.yml|*.toml|*.env|*.conf|\
   makefile|gnumakefile|dockerfile|.zshrc|.zshenv|.bashrc|\
   .bash_profile|.gitignore|.dockerignore)
      First='#'
      ;;
   js|jsx|ts|tsx|java|go|rs|c|h|cc|cpp|cxx|hpp|\
   *.js|*.jsx|*.ts|*.tsx|*.java|*.go|*.rs|*.c|*.h|\
   *.cc|*.cpp|*.cxx|*.hpp)
      First='//'
      ;;
   sql|lua|*.sql|*.lua)
      First='--'
      ;;
   ini|*.ini|.gitconfig)
      First=';'
      Second='#'
      ;;
   tex|*.tex)
      First='%'
      ;;
   none|text|txt|json|md|markdown|*.txt|*.json|*.md)
      # No supported full-line comment marker; still remove blanks.
      ;;
   *)
      print -u2 -r -- "nocom: unknown format '$Type'; specify -t TYPE"
      return 2
      ;;
   esac

   if (( Pager )); then
      if ! whence -p less >/dev/null 2>&1; then
         print -u2 -r -- 'nocom: --pager requires less'
         return 1
      fi
      # When a user exits less early, do not report the upstream SIGPIPE
      # as a failure of an otherwise successful viewing operation.
      unsetopt pipefail
      :Z:nocom:filter "$First" "$Second" "$Input" | command less -FRX
   else
      :Z:nocom:filter "$First" "$Second" "$Input"
   fi
}
