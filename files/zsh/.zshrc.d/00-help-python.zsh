########################################################################
#
# 00-help-python.zsh
#
# Explain Python venv and Conda management.
#
########################################################################

function :help:python
{
   print -P -- "%BPython Environments%b"
   print

   :help-wrap-indent 3 \
      "The %Bvstart%b and %Bvstop%b commands activate or deactivate" \
      "Python venv and Conda environments in this shell. They do not" \
      "create environments or install Python/Conda. A successful explicit" \
      "vstart inside a Git worktree also remembers that worktree's choice."
   print

   print -P -- "%BCommands%b"
   print

   :help-command "vstart"
   :help-wrap-indent 6 \
      "Activate the environment named after the current Git worktree."
   print

   :help-command "vstart name"
   :help-wrap-indent 6 \
      "Find the named environment and activate it."
   print

   :help-command "vstart -v|--venv [name]"
   :help-wrap-indent 6 \
      "Select a Python venv. Without name, use the Git worktree name."
   print

   :help-command "vstart -c|--conda [name]"
   :help-wrap-indent 6 \
      "Select a Conda environment, optionally by name."
   print

   :help-command "vstop"
   :help-wrap-indent 6 \
      "Deactivate the current environment and forget only the current Git" \
      "worktree's remembered choice, even from a subdirectory."
   print

   print -P -- "%BAutomatic worktree restoration%b"
   print

   :help-wrap-indent 3 \
      "A successful explicit vstart within a Git worktree remembers the" \
      "selected venv or Conda environment by that worktree's canonical path." \
      "Returning via cd, push, pop, or r restores it automatically, including" \
      "from or into subdirectories. Distinct worktrees and submodules may" \
      "remember different selections even when their names are identical."
   print

   :help-wrap-indent 3 \
      "Only worktrees in which you used vstart are remembered. Moving into" \
      "an unregistered worktree or outside Git retains the existing environment" \
      "behavior. A vstart outside Git does not register a workspace." \
      "Mappings live only in this shell; no files are written, and a new" \
      "shell starts without any remembered associations."
   print

   :help-wrap-indent 3 \
      "vstop forgets the association for the CURRENT worktree only, even" \
      "when called in a subdirectory; other worktrees remain registered." \
      "A later vstart enables restoration there again. Missing recorded" \
      "targets are skipped without deactivating the currently active env."
   print

   :help-example 'cd ~/projects/project-a; vstart'
   :help-example 'cd ~/projects/project-b; vstart --conda'
   :help-example 'cd ~/projects/project-a   # restores the first selection'
   print

   print -P -- "%BSearch directories%b"
   print

   :help-wrap-indent 3 \
      "Configure %BVENV_DIRS%b and %BCONDA_DIRS%b as ordered arrays" \
      "in %B$HOME/.zshrc.d/e0-python-env.zsh%b, based on the supplied" \
      "example. No locations are searched until configured."
   print

   :help-example "typeset -ga VENV_DIRS CONDA_DIRS"
   :help-example 'VENV_DIRS=( "$HOME/.venv" /opt/venv )'
   :help-example 'CONDA_DIRS=( "$HOME/.conda-envs" )'
   print

   :help-wrap-indent 3 \
      "A venv named %Bmyproject%b contains %Bbin/activate%b inside" \
      "its environment directory. A Conda environment contains" \
      "%Bconda-meta%b. Conda may optionally be loaded from the" \
      "site-specific %BCONDA_MODULE%b configured in the same file."
   print

   print -P -- "%BGit naming and ambiguity%b"
   print

   :help-wrap-indent 3 \
      "Without a name, %Bvstart%b uses the current Git worktree" \
      "basename. If the selected name is present in both venv and" \
      "Conda locations, choose a type explicitly."
   print

   :help-example "cd ~/projects/myproject"
   :help-example "vstart"
   :help-example "vstart --venv"
   :help-example "vstart --conda myproject"
   print

   print -P -- "%BPrompt indicators%b"
   print

   :help-wrap-indent 3 \
      "When a Git-matching environment is available but inactive," \
      "the prompt shows brown %Bvenv%b, %Bconda%b, or %Bvenv+conda%b." \
      "An active venv is blue and an active Conda environment is" \
      "orange. The Zsh prompt owns these indicators."
   print

   :help-command "help prompt"
   :help-wrap-indent 6 \
      "Show complete prompt color and layout guidance."
}
