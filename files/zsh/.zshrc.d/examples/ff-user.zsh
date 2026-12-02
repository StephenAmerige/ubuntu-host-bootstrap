########################################################################
#
# ff-user.zsh
#
# User-specific shell configuration loaded late in the startup sequence.
#
# Files in the a0-ff range are intended for site-specific or personal
# customization.  This file is sourced near the end of ~/.zshrc.d so it
# is a convenient place to override defaults or add local settings.
#
########################################################################

########################################################################
# Prompt spacing.
#
# Insert a blank line before each prompt.
#
# See:
#
#    help prompt
#
########################################################################

pgap on &>/dev/null

########################################################################
# Interactive Slurm session configuration.
#
# The "session" command starts an interactive Slurm allocation using
# predefined resource profiles.
#
# _SessionAccount specifies the Slurm account/project used for the
# allocation.
#
# _SessionPartition optionally selects the Slurm partition.
#
# _SessionQOS optionally selects the Slurm Quality of Service (QoS).
# Leave unset or empty to use the site's default; some sites require
# an explicit interactive QoS and a compatible partition.
#
# _SessionDisableGlobalRcs defaults to no (normal interactive Zsh startup).
# Set to yes only on systems with incompatible global Zsh startup files.
# This skips subsequent global RC files, not personal startup files, and
# may prevent site initialization such as the module shell function.
#
# _SessionShell specifies the shell executable started on the allocated
# compute node.
#
# See:
#
#    help session
#
# Examples:
#
#    typeset -g _SessionAccount=my_project
#    typeset -g _SessionPartition=development
#    typeset -g _SessionShell=/usr/bin/zsh
#    typeset -g _SessionDisableGlobalRcs=no
#
# On Hazel, interactive CPU jobs require this partition/QoS pair
# (with the appropriate account and shell settings above):
#
#    typeset -g _SessionPartition=compute_partners
#    typeset -g _SessionQOS=short
#
########################################################################

########################################################################
# PATH customization.
#
# addpath modifies PATH without introducing duplicate entries.
#
# Syntax:
#
#    addpath before <directory>
#    addpath after  <directory>
#
# "before" gives commands in the directory higher precedence.
# "after" gives existing PATH entries higher precedence.
#
# Examples:
#
#    addpath before "$HOME/bin"
#    addpath before /opt/local/bin
#    addpath after  /opt/vendor/bin
#
########################################################################

########################################################################
# MISCELLANEOUS customization
#
# This section includes other customization that a user might want.
#
# Examples:
#
#    export TZ='America/New_York'
########################################################################
