# dotfiles-core

Dotfiles tooling: a bare repo in `~/.dotfiles.git` with `$HOME` as its work tree, sparse checkout per OS (macOS and Linux), and a rerunnable installer. Config repos are git-level forks of this one: they merge `main` to pick up changes, and keep only their own config.

How it works, what a config repo provides, and how to change core: [`.config/dotfiles/README.md`](../.config/dotfiles/README.md).

To update a config repo to the latest core, run `dotfiles-core-update` on one of its machines, then `dotfiles push`. Other machines pick it up with `dotfiles-install`. Details: [Changing core and updating dotfiles repos](../.config/dotfiles/README.md#changing-core-and-updating-dotfiles-repos).

This README lives in `docs/` rather than the root so that core never adds a root file that would collide with a config repo's own `README.md`.
