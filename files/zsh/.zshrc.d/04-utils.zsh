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
