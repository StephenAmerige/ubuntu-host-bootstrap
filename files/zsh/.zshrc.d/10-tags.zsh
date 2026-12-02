# Remove every stored definition of a tag using literal name comparison.
# Keep the replacement in the same directory for an atomic rename, and
# preserve the existing file mode (including restrictive user permissions).
function :Z:remove-persisted-tag
{
   local Name=$1
   local TagFile="$HOME/.zshrc.d/a0-tags.zsh"
   local Temporary

   [[ -f $TagFile ]] || return 0

   Temporary=$(command mktemp "${TagFile}.XXXXXX") || return 1
   if ! command env LC_ALL=C Z_TAG_NAME="$Name" awk '
      !($1 == "tag" && $2 == "-s" && $3 == ENVIRON["Z_TAG_NAME"]) {
         print
      }' "$TagFile" > "$Temporary"; then
      command rm -f -- "$Temporary"
      return 1
   fi
   if ! command chmod --reference="$TagFile" -- "$Temporary" ||
      ! command mv -f -- "$Temporary" "$TagFile"; then
      command rm -f -- "$Temporary"
      return 1
   fi
}

# addtag <name> <dir>  - sets tag <name> to <dir> and updates $HOME/.zshrc.d/a0-tags.zsh
addtag()
{
   local WriteTag=true
   if [[ $1 = -s ]]; then
      WriteTag=false
      shift
   fi

   eval export "$1"="$(readlink -f "${2:-.}")"

   if $WriteTag; then
      :Z:remove-persisted-tag "$1" || return 1
      echo "tag -s $1 $2" >> "$HOME/.zshrc.d/a0-tags.zsh"
      LC_ALL=C command sort -o "$HOME/.zshrc.d/a0-tags.zsh" -- "$HOME/.zshrc.d/a0-tags.zsh"
   fi
}

# tag <name>        - set <name> as the tag for the present working directory (PWD)
# tag <name> <dir>  - set <name> as the tag for the given directory (<dir>)
# tag               - show all tags
tag()
{
   local TagOption=
   if [[ $1 = -s ]]; then
      TagOption="-s"
      shift
   fi
   case $# in
   0) if [[ ! -f $HOME/.zshrc.d/a0-tags.zsh ]]; then
         mkdir -p "$HOME"/.zshrc.d
         touch "$HOME"/.zshrc.d/a0-tags.zsh
      fi
      # Keep names and paths aligned; the separator is display-only.
      command sed -E \
         -e 's/^[[:space:]]*tag[[:space:]]+-s[[:space:]]+//' \
         -e 's/[[:space:]]+/=/' "$HOME/.zshrc.d/a0-tags.zsh" | :Z:align -d '=';;
   1) addtag $TagOption "$1" "$PWD";;
   2) addtag $TagOption "$1" "$2";;
   esac
}

# rmtag <name>      - remove tag named <name> if it exists
rmtag()
{
   if [[ -n $1 ]]; then
      :Z:remove-persisted-tag "$1" || return 1
      unset -- "$1"
   fi
}
