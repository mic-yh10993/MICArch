# Fish shell configuration for MICArch
# ChromeOS-style prompt and aliases

# Starship prompt (if available)
if type -q starship
    starship init fish | source
end

# Aliases
alias ls='ls --color=auto --group-directories-first'
alias ll='ls -lh'
alias la='ls -lah'
alias lt='ls -lht'
alias grep='grep --color=auto'
alias df='df -h'
alias du='du -h'
alias free='free -h'
alias ps='ps auxf'
alias mkdir='mkdir -pv'
alias wget='wget -c'
alias ping='ping -c 5'
alias ports='ss -tulanp'
alias myip='curl -s https://api.ipify.org'
alias update='sudo pacman -Syu'
alias install='sudo pacman -S'
alias search='pacman -Ss'
alias remove='sudo pacman -Rns'
alias orphans='pacman -Qtdq'
alias cleanup='sudo pacman -Rns $(pacman -Qtdq)'
alias yay-install='yay -S'
alias yay-search='yay -Ss'
alias yay-update='yay -Syu'

# Git aliases
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git pull'
alias gd='git diff'
alias glog='git log --oneline --graph --decorate -20'

# System aliases
alias reboot='systemctl reboot'
alias poweroff='systemctl poweroff'
alias suspend='systemctl suspend'
alias hibernate='systemctl hibernate'
alias logs='journalctl -f'
alias services='systemctl list-units --type=service --state=running'

# Path additions
set -gx PATH $HOME/.local/bin $PATH
set -gx PATH $HOME/.cargo/bin $PATH

# Editor
set -gx EDITOR nvim
set -gx VISUAL nvim

# History
set -gx HISTFILE $HOME/.local/share/fish/fish_history
set -gx HISTSIZE 10000

# Colors
set -gx CLICOLOR 1
set -gx CLICOLOR_FORCE 1

# FZF
if type -q fzf
    source /usr/share/fzf/key-bindings.fish
    source /usr/share/fzf/completion.fish
end

# Auto-start niri compositor on tty1 or ttyS0 (live session graphical login)
if [ "$(tty)" = "/dev/tty1" ] || [ "$(tty)" = "/dev/ttyS0" ] && status is-interactive
    exec niri
end

# Welcome message
if status is-interactive
    if type -q fastfetch
        fastfetch --logo none
    else
        echo "Welcome to MICArch - Lightweight ChromeOS-style Arch"
        echo "Run 'niri' to start the desktop, or use Super+Return for terminal"
    end
end