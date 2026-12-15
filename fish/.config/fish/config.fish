# ~/.config/fish/config.fish

# Disable the default greeting
function fish_greeting
end

# Aliases
alias ll 'eza -l --icons'
alias lla 'll -a'
alias tree 'eza --icons --tree'
alias vim 'nvim'
alias ff 'fastfetch'
alias lg 'lazygit'
alias v 'nvim'
alias t 'tmux'
alias update 'sudo pacman -Syu'

starship init fish | source
export PATH="$HOME/.local/bin:$PATH"
