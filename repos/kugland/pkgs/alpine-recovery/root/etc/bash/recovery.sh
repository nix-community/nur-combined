# Sourced by Alpine's /etc/bash/bashrc, in login shells too.
# Like zk's "simple" prompt: red host for root, green user@host otherwise.
if [ "$EUID" -eq 0 ]; then
  PS1='\[\e[1;31m\]\h'
else
  PS1='\[\e[1;32m\]\u@\h'
fi
PS1+='\[\e[39m\]:\[\e[34m\]\w\[\e[0m\]\$ '
