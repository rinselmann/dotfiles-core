# dotfiles-core

The tooling shared by my dotfiles repos. Each dotfiles repo is a git-level fork of [dotfiles-core](https://github.com/rinselmann/dotfiles-core): it merged core's history once and merges `core/main` to update. Core holds the mechanism, and each dotfiles repo holds only its config.

## How it works

- **Bare repo.** The dotfiles repo is a bare repo in `~/.dotfiles.git` whose work tree is `$HOME`. Its `.gitignore` ignores everything, so files are added with `dotfiles add -f`.
- **Sparse checkout.** Each machine checks out only the files in `.config/dotfiles/sparse/common` plus `sparse/<os>`, where `<os>` is `macos` or `linux`. An OS without a list isn't supported by that repo.
- **Installer.** `.config/dotfiles/install` sets up or updates a machine and is safe to rerun. It:
  - checks out the sparse files, moving any untracked file in the way to `~/.dotfiles-backup/<time>/`
  - installs software: Homebrew, nvm and `~/Brewfile` on macOS; `jq` and `.config/dotfiles/apt-packages` on Linux
  - installs the Claude plugins listed for the machine's OS and [class](#machine-class)
  - writes the generated and linked files below
  - runs the repo's hooks, then lists what is left to do by hand

  `--check` reports drift and changes nothing. `--class NAME` sets the [machine class](#machine-class).

## Shell functions

`shell.sh` defines these. Source it from each shell rc:

```
[ -r ~/.config/dotfiles/shell.sh ] && . ~/.config/dotfiles/shell.sh
```

- `dotfiles …` runs git on the bare repo. `dotfiles pull` runs `dotfiles-install` instead, because with sparse checkout a plain pull silently overwrites an untracked file that an incoming commit adds.
- `dotfiles-install [--check] [--class NAME]` fetches `origin/main` and runs the installer from it, so an update can change the installer itself.
- Sourcing `shell.sh` exports `DOTFILES_MACHINE_CLASS` from `~/.config/dotfiles/machine-class`, and `dotfiles-install` reloads it after it runs.
- `dotfiles-core-update [ref]` merges dotfiles-core (default `main`) into the repo, then runs `test`. It doesn't push.

## What a dotfiles repo provides

| What | Where | Required |
|---|---|---|
| sparse lists | `.config/dotfiles/sparse/common` (must include `/.config/dotfiles/`), `sparse/<os>` | `common` + one per supported OS |
| Claude settings | `.claude/settings.base.json` and its [layers](#claude-settings-and-plugins) | optional; `settings.json` is generated only if the base exists, and every layer is optional |
| Claude plugins | `.config/dotfiles/claude-plugins` and its [layers](#claude-settings-and-plugins): tab-separated marketplace, source, plugin | optional |
| packages | `~/Brewfile` (macOS), `.config/dotfiles/apt-packages`, one per line (Linux) | optional |
| git per OS | `.config/git/<os>.gitconfig`, linked to `~/.config/git/os.gitconfig` for `.gitconfig` to include | optional |
| extra steps | `.config/dotfiles/hooks/common/*.sh`, `hooks/<os>/*.sh` | optional |
| shell hookup | a shell rc that sources `shell.sh` | yes |

## Generated and linked files

- `~/.claude/settings.json` is `.claude/settings.base.json` deep-merged with its [layers](#claude-settings-and-plugins). Don't edit it in place: edit a layer and run `dotfiles-install`. `--check` shows when Claude has rewritten it.
- `~/.config/git/os.gitconfig` links to `~/.config/git/<os>.gitconfig` when that file exists.

## Claude settings and plugins

Both can vary by OS, by [machine class](#machine-class), and by the two together. The file name says which machines a file applies to. For example, on a Mac with the class `work`:

| Applies to | Settings, in `.claude/` | Plugins, in `.config/dotfiles/` |
|---|---|---|
| every machine | `settings.base.json` | `claude-plugins` |
| an OS | `settings.macos.json` | `claude-plugins.macos` |
| a class | `settings.work.json` | `claude-plugins.work` |
| an OS and class | `settings.macos.work.json` | `claude-plugins.macos.work` |

- **Settings** are merged in that order, and later files win. Objects merge deeply, but an array (such as `permissions.allow`) replaces the earlier one. List each file in `sparse/common` or `sparse/<os>`, or it won't be checked out. A class file is checked out on machines of every class, and only used on its own.
- **Plugins** add up: the installer installs those in every file that applies. `settings.json` is regenerated afterwards, so also enable each plugin under `enabledPlugins` in a settings file that applies to the same machines. Changing class doesn't uninstall plugins.

## Machine class

A machine can have a class, an arbitrary name such as `work` or `personal`, so that one repo can serve different kinds of machine. Set it once:

```
dotfiles-install --class work
```

The installer saves it in `~/.config/dotfiles/machine-class` (untracked, so local to the machine), and later runs use it without the flag. It takes the class from `--class`, else that file, else `$DOTFILES_MACHINE_CLASS`. A class is letters, digits, `-` and `_`, and can't be `base`, `common`, `local`, `macos` or `linux`, which would collide with other Claude settings files. With no class, the variable is empty. To change it, run `--class` again; to remove it, delete the file.

The class selects [Claude settings and plugins](#claude-settings-and-plugins). The installer also exports it as `DOTFILES_MACHINE_CLASS` to the hooks, and `shell.sh` exports it in every shell.

A `Brewfile` can't use that variable: Homebrew drops every environment variable that doesn't start with `HOMEBREW_` before it reads one. Read the file instead, which also works when `brew bundle` is run by hand:

```ruby
class_file = File.expand_path("~/.config/dotfiles/machine-class")
machine_class = File.exist?(class_file) ? File.read(class_file).strip : ""

case machine_class
when "work" then cask "slack"
when "personal" then cask "steam"
end
```

`--check --class NAME` reports drift when the saved class differs from `NAME`.

## Hooks

Hooks are the place for anything one repo needs that the others don't, such as a tool built from source or links into another project. The installer sources `hooks/common/*.sh` and then `hooks/<os>/*.sh`, in name order (so name them `10-…`, `20-…`). They run after software and generated files, with `--check` too. A hook can use:

- `$os`, `$check` (1 under `--check`), `$skip_software` (1 in tests) and `$conf` (`~/.config/dotfiles`)
- `$DOTFILES_MACHINE_CLASS`, the [machine class](#machine-class), empty if there is none
- `changed "msg"` to record a change, `report "msg"` to record drift under `--check`, and `todo+=("msg")` to add a by-hand step
- `link TARGET PATH`, which links or reports drift
- `dotfiles …`

A hook that installs software starts with `((check || skip_software)) && return 0`. A failing command stops the installer.

## Who owns which file

Core owns these files, and nothing else:
- `.config/dotfiles/install`, `shell.sh`, `test` and `README.md`
- `.github/` and `docs/`

The dotfiles repo owns everything else, including `README.md`, `.gitignore` and everything under `.config/dotfiles/` that isn't listed above. **Never edit a core-owned file in a dotfiles repo.** Change dotfiles-core instead, then merge it. Because no file is owned by both, merges never conflict.

## Changing core and updating dotfiles repos

### 1. Change dotfiles-core

Make the change in a clone of dotfiles-core, run `.config/dotfiles/test --fixture .github/fixture`, and merge it into `main` through a pull request. CI runs the same test on Ubuntu and macOS.

### 2. Merge it into each dotfiles repo

On one machine per dotfiles repo, run:

```
dotfiles-core-update          # or dotfiles-core-update <ref> for a branch, tag or commit
```

`dotfiles-core-update` does the following:
1. adds the `core` remote if it's missing
2. fetches core's `main` (or the given ref)
3. merges it with `--no-ff`, as "Merge dotfiles-core <sha>"
4. runs `test` against the result

If the repo already has that commit, it says so and changes nothing. It never pushes.

When it reports that the tests pass, check the merge (`dotfiles log --stat -1`) and push it:

```
dotfiles push
```

To author the merge with a different identity than the machine's git config, for example when the dotfiles repo is under another account, set it for that one command:

```
GIT_AUTHOR_EMAIL=<email> GIT_COMMITTER_EMAIL=<email> dotfiles-core-update
```

If the merge stops with conflicts, they are on core-owned files that were edited in the dotfiles repo. Take core's version with `dotfiles checkout --theirs -- <path>`, then `dotfiles commit`. If the tests fail, `dotfiles reset --hard ORIG_HEAD` undoes the merge.

### 3. Update the other machines

Each other machine that uses the dotfiles repo picks up the change with:

```
dotfiles-install
```

Then open a new shell if `shell.sh` changed.

### Keep core's history in dotfiles repos

A dotfiles repo stays a fork of core only while core's commits are in its history.

- **Pull requests:** when a change to a dotfiles repo goes through a pull request and includes a core merge, merge it with **"Create a merge commit"**. A squash or rebase drops core's history. You can turn those two options off in the repo's settings.
- **If it was dropped anyway:** `git merge-base --is-ancestor core/main HEAD` fails. Run `dotfiles-core-update` again: core's files already match, so the merge changes no files and only restores the history. Push it.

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
- `settings.json` is the merge of its layers, with no class and after changing class
- a rerun changes nothing
- `--check` reports no drift
- `--class` saves the machine class, a rerun keeps it, `--check` reports a different one, and an invalid or reserved one is refused

On macOS it uses `/bin/bash` (3.2), as on a new Mac.
