export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=(git sudo)

# Persist zsh history in the mounted ~/.local volume
export HISTFILE="$HOME/.local/state/zsh/history"
HISTSIZE=100000
SAVEHIST=100000
mkdir -p "$(dirname "$HISTFILE")"

source "$ZSH/oh-my-zsh.sh"

# Editor (same as the host PC)
export EDITOR='nvim'
export VISUAL='nvim'
alias vim='nvim'
alias nv='nvim'

# Common aliases
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias reload='source "$HOME/.zshrc"'

# Workspace shortcuts
alias ws='cd "$HOME/workspace"'
alias aesd='cd "$HOME/workspace/aeld-assignment-1"'

# Buildroot helper: br <target...> (output dir defaults to ~/workspace/br-output)
br() {
    local out="${BR_OUT:-$HOME/workspace/br-output}"
    make -C "$HOME/workspace/buildroot" O="$out" "$@"
}

# Yocto (Poky) build environment: yocto-env [build-dir]
yocto-env() {
    local build_dir="${1:-$HOME/workspace/yocto/build}"
    cd "$HOME/workspace/yocto/poky" || return 1
    source oe-init-build-env "$build_dir"
}

# GitHub Actions self-hosted runner: actions-runner-setup [owner/repo] [token]
actions-runner-setup() {
    local repo="${1:-kimthon/aeld-assignment-1}"
    local token="${2:-}"
    if [[ -z "$token" ]]; then
        token="$(gh api -X POST "repos/${repo}/actions/runners/registration-token" --jq .token)" || {
            echo "gh 인증이 필요합니다. 먼저 'gh auth login'을 실행하세요." >&2
            return 1
        }
    fi
    (cd /opt/actions-runner && ./config.sh \
        --url "https://github.com/${repo}" \
        --token "${token}" \
        --name "$(hostname)" \
        --labels docker \
        --work "$HOME/.gh-runner-work" \
        --unattended --replace)
}

# Run the configured GitHub Actions runner in the foreground
actions-runner-run() {
    (cd /opt/actions-runner && ./run.sh)
}

# Only load TTY-only ZLE plugins/prompt when running in a real terminal
if [[ -t 0 && -t 1 && "${TERM:-}" != "dumb" ]]; then
    # fzf key bindings (Ubuntu package location)
    if command -v fzf >/dev/null 2>&1; then
        [[ -f /usr/share/doc/fzf/examples/key-bindings.zsh ]] && source /usr/share/doc/fzf/examples/key-bindings.zsh
        [[ -f /usr/share/doc/fzf/examples/completion.zsh ]] && source /usr/share/doc/fzf/examples/completion.zsh
    fi

    command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"
    command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh)"

    # Keep syntax highlighting loaded last
    if [[ -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
        source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
    fi
    if [[ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
        source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
    fi
fi
