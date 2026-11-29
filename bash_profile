# Login shells (TTY and display manager): load the environment, then the interactive config
source ~/.config/bash/envs
[[ -f ~/.bashrc ]] && . ~/.bashrc
