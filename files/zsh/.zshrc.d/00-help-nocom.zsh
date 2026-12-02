########################################################################
#
# 00-help-nocom.zsh
#
# Explain the inspection-only removal of blank and comment-only lines.
#
########################################################################

function :help:nocom
{
   print -P -- "%BNocom: Comment-Only Line Filter%b"
   print

   print -P -- "%BSynopsis%b"
   print

   :help-command "nocom [file]"
   :help-command "nocom [-t TYPE|--type TYPE] [file|-]"
   :help-command "nocom [-p|--pager] [file|-]"
   :help-command "nocom --help"
   print

   :help-wrap-indent 3 \
      "Display a compact view of a file or piped text by removing blank" \
      "lines and lines whose first non-whitespace characters are a recognized" \
      "full-line comment prefix. Keep retained lines, their indentation, and" \
      "inline comments unchanged. Never modify the input file."
   print

   print -P -- "%BInput and language detection%b"
   print

   :help-wrap-indent 3 \
      "When a file is named, choose comment prefixes from its extension or" \
      "a recognized basename such as .zshrc, Makefile, or Dockerfile." \
      "With no filename or with '-', read stdin and default to '#' comments." \
      "A pipe does not retain the name or language of the source file."
   print

   :help-command "-t TYPE, --type TYPE"
   :help-wrap-indent 6 \
      "Override automatic detection, particularly for piped input." \
      "Also supports -tTYPE and --type=TYPE."
   print

   :help-command "-p, --pager"
   :help-wrap-indent 6 \
      "Show filtered text through less -FRX; otherwise write to stdout" \
      "for convenient use in pipelines."
   print

   print -P -- "%BRecognized formats%b"
   print

   :help-wrap-indent 3 \
      "Shell scripts and common configuration formats (sh, zsh, py, yaml," \
      "toml, Makefile, Dockerfile, .env, .conf): #"
   :help-wrap-indent 3 \
      "JavaScript, TypeScript, Java, Go, Rust, C/C++ source files: //"
   :help-wrap-indent 3 \
      "SQL and Lua: --"
   :help-wrap-indent 3 \
      "INI and .gitconfig: ; or #"
   :help-wrap-indent 3 \
      "TeX: %"
   :help-wrap-indent 3 \
      "Plain text, Markdown, and JSON: remove blank lines only."
   :help-wrap-indent 3 \
      "For a file with an unknown extension, specify -t TYPE." \
      "Use -t none to remove only blank lines."
   print

   print -P -- "%BExamples%b"
   print

   :help-example 'nocom ~/.zshrc'
   :help-example 'nocom -p ./script.py'
   :help-example 'cat program.js | nocom -t js | less'
   :help-example 'nocom -t ini ./settings.unknown'
   :help-example 'nocom script.zsh | grep export'
   print

   print -P -- "%BImportant limitations%b"
   print

   :help-wrap-indent 3 \
      "This is a line-oriented viewing convenience, NOT a programming" \
      "language parser. A line inside a multiline string or shell heredoc" \
      "may be discarded incorrectly. Block comments such as /* ... */ and" \
      "<!-- ... --> are not parsed or removed. Shebangs (#!) and directives" \
      "such as #SBATCH or #PBS are treated as hash-comment lines."
   print

   :help-wrap-indent 3 \
      "Use only for inspection, not for producing executable replacement" \
      "source or automatically rewriting files. If the result could change" \
      "meaning, inspect the original instead."
}
