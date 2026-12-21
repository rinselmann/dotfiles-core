# dotfiles-core shell functions, for bash and zsh. Source this from your shell rc:
#   [ -r ~/.config/dotfiles/shell.sh ] && . ~/.config/dotfiles/shell.sh
# Functions, not aliases: `dotfiles pull` must run dotfiles-install, because with sparse checkout a
# plain pull silently overwrites untracked files that an incoming commit adds.

unalias dotfiles dotfiles-install dotfiles-core-update 2>/dev/null

# The machine class that `dotfiles-install --class NAME` saved, for the Brewfile and anything else
# that runs from this shell, such as `brew bundle cleanup`.
_dotfiles_load_class() {
    if [ -r "$HOME/.config/dotfiles/machine-class" ]; then
        DOTFILES_MACHINE_CLASS=$(cat "$HOME/.config/dotfiles/machine-class")
        export DOTFILES_MACHINE_CLASS
    fi
}
_dotfiles_load_class

dotfiles() {
    if [ "$1" = pull ]; then
        shift
        [ $# -gt 0 ] && echo "dotfiles: ignoring pull options: $*" >&2
        echo "dotfiles: running dotfiles-install instead of pull" >&2
        dotfiles-install
        return
    fi
    git --git-dir="$HOME/.dotfiles.git/" --work-tree="$HOME" "$@"
}

# Runs the latest installer from the repo, so an update can change the installer itself. Then
# reloads the machine class, which `--class` may have changed.
dotfiles-install() {
    local rc
    git --git-dir="$HOME/.dotfiles.git" fetch -q origin main &&
        bash <(git --git-dir="$HOME/.dotfiles.git" show FETCH_HEAD:.config/dotfiles/install) "$@"
    rc=$?
    _dotfiles_load_class
    return $rc
}

# Merges dotfiles-core (default: main) into this machine's dotfiles repo, then tests the result.
# It doesn't push: check the merge, then `dotfiles push`.
dotfiles-core-update() {
    local ref="${1:-main}" url="${DOTFILES_CORE_URL:-https://github.com/rinselmann/dotfiles-core.git}" sha
    dotfiles remote get-url core >/dev/null 2>&1 || dotfiles remote add core "$url" || return
    dotfiles fetch -q core "$ref" || return
    sha=$(dotfiles rev-parse --short FETCH_HEAD) || return
    if dotfiles merge-base --is-ancestor FETCH_HEAD HEAD; then
        echo "dotfiles-core-update: already has dotfiles-core $sha"
        return 0
    fi
    if dotfiles merge-base HEAD FETCH_HEAD >/dev/null 2>&1; then
        (cd "$HOME" && dotfiles merge --no-ff -m "Merge dotfiles-core $sha" FETCH_HEAD)
    else
        (cd "$HOME" && dotfiles merge --no-ff --allow-unrelated-histories -m "Merge dotfiles-core $sha" FETCH_HEAD)
    fi || {
        echo "dotfiles-core-update: resolve the conflicts, then \`dotfiles commit\`." >&2
        echo "  Core owns its files (see ~/.config/dotfiles/README.md): take theirs with \`dotfiles checkout --theirs -- <path>\`." >&2
        return 1
    }
    bash "$HOME/.config/dotfiles/test" --git-dir "$HOME/.dotfiles.git" --ref HEAD &&
        echo "dotfiles-core-update: merged dotfiles-core $sha and the tests pass. Push with \`dotfiles push\`."
}
