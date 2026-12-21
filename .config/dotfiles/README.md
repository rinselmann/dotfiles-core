# dotfiles-core

The tooling shared by my dotfiles repos. Each dotfiles repo is a git-level fork of [dotfiles-core](https://github.com/rinselmann/dotfiles-core): it merged core's history once and merges `core/main` to update. Core holds the mechanism, and each dotfiles repo holds only its config.

## How it works

- **Bare repo.** The dotfiles repo is a bare repo in `~/.dotfiles.git` whose work tree is `$HOME`. Its `.gitignore` ignores everything, so files are added with `dotfiles add -f`.
- **Sparse checkout.** Each machine checks out only the files in `.config/dotfiles/sparse/common` plus `sparse/<os>`, where `<os>` is `macos` or `linux`. An OS without a list isn't supported by that repo.
- **Installer.** `.config/dotfiles/install` sets up or updates a machine and is safe to rerun. It:
  - checks out the sparse files, moving any untracked file in the way to `~/.dotfiles-backup/<time>/`
  - installs software: Homebrew, nvm and `~/Brewfile` on macOS; `jq` and `.config/dotfiles/apt-packages` on Linux
  - installs the Claude plugins in `.config/dotfiles/claude-plugins.<os>`
  - writes the generated and linked files below
  - runs the repo's hooks, then lists what is left to do by hand

  `--check` reports drift and changes nothing.

## Shell functions

`shell.sh` defines these. Source it from each shell rc:

```
[ -r ~/.config/dotfiles/shell.sh ] && . ~/.config/dotfiles/shell.sh
```

- `dotfiles …` runs git on the bare repo. `dotfiles pull` runs `dotfiles-install` instead, because with sparse checkout a plain pull silently overwrites an untracked file that an incoming commit adds.
- `dotfiles-install [--check]` fetches `origin/main` and runs the installer from it, so an update can change the installer itself.
- `dotfiles-core-update [ref]` merges dotfiles-core (default `main`) into the repo, then runs `test`. It doesn't push.

## What a dotfiles repo provides

| What | Where | Required |
|---|---|---|
| sparse lists | `.config/dotfiles/sparse/common` (must include `/.config/dotfiles/`), `sparse/<os>` | `common` + one per supported OS |
| Claude settings | `.claude/settings.base.json`, `.claude/settings.<os>.json` | optional; `settings.json` is generated only if the base exists, and an OS layer is optional |
| Claude plugins | `.config/dotfiles/claude-plugins.<os>`: tab-separated marketplace, source, plugin | optional |
| packages | `~/Brewfile` (macOS), `.config/dotfiles/apt-packages`, one per line (Linux) | optional |
| git per OS | `.config/git/<os>.gitconfig`, linked to `~/.config/git/os.gitconfig` for `.gitconfig` to include | optional |
| extra steps | `.config/dotfiles/hooks/common/*.sh`, `hooks/<os>/*.sh` | optional |
| shell hookup | a shell rc that sources `shell.sh` | yes |

## Generated and linked files

- `~/.claude/settings.json` is `.claude/settings.base.json` deep-merged with `settings.<os>.json`. Don't edit it in place: edit a layer and run `dotfiles-install`. `--check` shows when Claude has rewritten it.
- `~/.config/git/os.gitconfig` links to `~/.config/git/<os>.gitconfig` when that file exists.

## Hooks

Hooks are the place for anything one repo needs that the others don't, such as a tool built from source or links into another project. The installer sources `hooks/common/*.sh` and then `hooks/<os>/*.sh`, in name order (so name them `10-…`, `20-…`). They run after software and generated files, with `--check` too. A hook can use:

- `$os`, `$check` (1 under `--check`), `$skip_software` (1 in tests) and `$conf` (`~/.config/dotfiles`)
- `changed "msg"` to record a change, `report "msg"` to record drift under `--check`, and `todo+=("msg")` to add a by-hand step
- `link TARGET PATH`, which links or reports drift
- `dotfiles …`

A hook that installs software starts with `((check || skip_software)) && return 0`. A failing command stops the installer.

## Who owns which file

Core owns these files, and nothing else:
- `.config/dotfiles/install`, `shell.sh`, `test` and `README.md`
- `.github/` and `docs/`

The dotfiles repo owns everything else, including `README.md`, `.gitignore` and everything under `.config/dotfiles/` that isn't listed above. **Never edit a core-owned file in a dotfiles repo.** Change dotfiles-core instead, then merge it. Because no file is owned by both, merges never conflict.

## Changing core

1. Make the change in a clone of dotfiles-core (through a pull request), and run `.config/dotfiles/test --fixture .github/fixture`.
2. On one machine per dotfiles repo, run `dotfiles-core-update`, check the merge, and run `dotfiles push`.
3. Other machines pick it up with `dotfiles-install`.

## Making a repo a fork of core

A new dotfiles repo can start from core's `main`. An existing one joins once:

```
dotfiles remote add core https://github.com/rinselmann/dotfiles-core.git
dotfiles-core-update
```

The first merge uses `--allow-unrelated-histories`. Any conflicts are on core-owned paths, such as an older copy of `install`. Take core's version with `dotfiles checkout --theirs -- <path>`, then `dotfiles commit`.

## Testing

```
.config/dotfiles/test [--git-dir DIR] [--ref REF]   # a dotfiles repo, default ~/.dotfiles.git at HEAD
.config/dotfiles/test --fixture .github/fixture     # core's own fixture
```

The test runs in throwaway home folders, once for each OS the repo has a sparse list for, with software installs skipped. It checks that:
- the checked-out files are exactly the selected ones
- an untracked file in the way is moved aside
- `settings.json` is the merge of its layers
- a rerun changes nothing
- `--check` reports no drift

On macOS it uses `/bin/bash` (3.2), as on a new Mac.
