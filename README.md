# dotfiles

Personal macOS, Ubuntu/Debian, and Windows + WSL (Ubuntu) environment managed with [chezmoi](https://www.chezmoi.io/). This repository keeps shell, Neovim, Git, and terminal configuration reproducible across machines using Homebrew on macOS, apt (plus upstream release binaries) on Linux and WSL, and WezTerm on Windows.

## Quick Start

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/RyanJamesCaldwell/dotfiles/main/install.sh)"
```

The bootstrap script detects the operating system, installs the essential dependencies, and applies the chezmoi-managed files.

```bash
./install.sh            # full install
./install.sh --minimal  # shell + editor essentials only (also: DOTFILES_MINIMAL=1)
```

`--minimal` skips GUI applications, fonts, language-runtime managers, and heavy services — useful for servers, containers, and CI. When bootstrapping remotely, prefer the environment variable, because `bash -c` assigns the first extra argument to `$0`:

```bash
DOTFILES_MINIMAL=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/RyanJamesCaldwell/dotfiles/main/install.sh)"
```

## Platform Support

| Platform | Package source | Notes |
| --- | --- | --- |
| macOS | Homebrew (`Brewfile`) | Reference platform; the rendered configuration is unchanged by Linux support. |
| Ubuntu / Debian | apt + upstream release binaries in `~/.local/bin` | Neovim 0.12+, Tree-sitter CLI 0.26.1+, starship, chezmoi, lazygit, and (when apt is too old) fzf/eza/delta/gh come from upstream releases. |
| Windows + WSL (Ubuntu) | WezTerm on Windows + Ubuntu bootstrap in WSL | Run `./install.sh` inside WSL Ubuntu; WezTerm runs natively on Windows and connects to `WSL:Ubuntu`. |

Configuration is kept as close to identical as the platforms allow. Differences are expressed as chezmoi conditionals on `.chezmoi.os`, so each machine gets a single-platform `~/.zshrc` rather than runtime branching:

- Homebrew paths, `terminal-notifier`, and the `Library/pnpm` prefix are macOS-only.
- Linux and WSL use `notify-send`, `~/.local/share/pnpm`, and `/usr/share/zsh-*` plugin paths.
- macOS-only tools (`jordanbaird-ice`, `meetingbar`, `terminal-notifier`, `openapi-generator`) are simply not installed on Linux; the shell degrades gracefully when a tool is absent.

The parity table mapping every `Brewfile` entry to its Linux equivalent lives in a comment block inside `install.sh`.

`oven-sh/bun` and `stripe/stripe-cli` are third-party taps, and Homebrew refuses to load formulae from non-official taps unless they are trusted. Their `Brewfile` entries carry `trusted: true`, so `brew bundle` records the trust before installing and no manual `brew trust` step is needed.

### Windows + WSL

On Windows, WezTerm runs natively on the host while Zsh, Neovim, Git, Starship, and CLI tools run inside WSL Ubuntu:

1. Install WSL with Ubuntu (`wsl --install -d Ubuntu`) and install [WezTerm](https://wezfurlong.org/wezterm/) on Windows.
2. Inside WSL Ubuntu, run the Quick Start command (`./install.sh`, or `./install.sh --minimal`):
   - Full WSL installs skip the Linux WezTerm `.deb` package and install `DEVCOM.JetBrainsMonoNerdFont` on Windows through `winget.exe` when missing.
   - The Linux bootstrap switches the login shell to `zsh` with `sudo chsh`, and `chezmoi apply` copies `~/.wezterm.lua` to `%USERPROFILE%\.wezterm.lua` on Windows automatically (`run_after_95-sync-wezterm-wsl.sh.tmpl`) when applying to `$HOME` outside CI.
3. Open WezTerm on Windows. `dot_wezterm.lua` detects Windows (`wezterm.target_triple:find("windows")`), sets `config.default_domain = "WSL:Ubuntu"`, and sets `config.window_decorations = "TITLE | RESIZE"` so the title bar stays visible.
4. Run `gh auth login` in WSL for HTTPS Git access and private configuration sync. `dot_gitconfig` configures `gh auth git-credential` for `https://github.com` and `https://gist.github.com`, and includes `~/.gitconfig.local` at the end for machine-local Git settings that survive `chezmoi update`.

## Highlights

- **Shell**: Zsh with oh-my-zsh, fzf integration, starship prompt, lazy nvm/asdf loading, aliases tuned for git, and `wt` sourced from `~/.config/wt/wt.zsh`.
- **Editor**: Neovim 0.12+ with a Kickstart-based setup, Tree-sitter highlighting/indentation, Stylua formatting, and lazily-loaded plugins.
- **Terminal**: WezTerm configuration for pane-focused workflows, synchronized theme palettes (`nightshade` default), JetBrainsMono Nerd Font, and Windows `WSL:Ubuntu` defaults.
- **Git**: Delta side-by-side diffs, `gh auth git-credential` helpers for GitHub, and `~/.gitconfig.local` for machine-local overrides.
- **Packages**: Brewfile defines CLI tools (asdf, gh, ripgrep, etc.) and GUI apps (WezTerm, ngrok, 1Password CLI).

## Theming

A theme is one word that repaints everything: the Starship prompt, Neovim, and
WezTerm all follow `~/.config/theme/current`.

| Theme | Look |
| --- | --- |
| `nightshade` | Default. Deep plum under mint, gold and lilac |
| `aurora` | Cold navy sky lit by pastel green, pink and ice blue |
| `abyss` | Deep water. Teal-navy with aqua, coral and seafoam |
| `rosepine` | Rosé Pine Moon |

The first three are cut from one template, so they share an identical
prompt silhouette and highlight set — switching between them changes colour
without moving anything. Each pairs a softly tinted (never near-black) base with
five distinct pastel hues, so syntax stays legible at low contrast:

```
~/dev/dotfiles main +234 -29 lua v5.4.7 ──────────── jobs 2 ×130 12s 23:39
❯
```

Identity and context sit on the left, a hairline rule pushes transient state
(failed exit codes, background jobs, command duration, clock) to the right edge,
and the second line holds nothing but the caret. Git is reduced to the branch
plus the working-tree churn (`+234 -29`) rather than a row of per-file status
flags, and there are no devicons at all, so the prompt reads the same over a
plain SSH session or in any terminal without a patched font.

- **From the shell**:
  - `theme` or `theme current` shows the active theme
  - `theme list` lists every name
  - `theme preview` renders each prompt inline so you can compare them
  - `theme pick` opens an fzf picker, with a numbered fallback
  - `theme <name>` applies a theme
- **From Neovim**: `:ThemeSet <name>` (with completion) or `:ThemeToggle` to cycle
- **From WezTerm**: reads the state file and restyles automatically, within ~1s

Changes are persisted, and every already-open shell picks them up on its next
prompt, so switching in one window follows you everywhere.

Adding a theme means writing a palette, not writing theme files. The Starship
`.toml` and the Neovim Lua module are generated from a single palette in
[`tools/gen-themes.py`](tools/gen-themes.py) — run it with no arguments to
regenerate, `--check` to assert nothing is stale (CI does this), and
`--wezterm <name>` to print the WezTerm blocks. `AGENTS.md` has the full
contract.

Theme files live in:

- `dot_config/starship/themes/<name>.toml` for the prompt
- `dot_config/nvim/lua/custom/<name>.lua` for the editor
- `dot_wezterm.lua` for the terminal palette and tab bar

Adding a theme means touching all three plus `THEME_CHOICES` in `dot_zshrc.tmpl`
and `theme_order` in `dot_config/nvim/init.lua`; `verify-dotfiles.sh` asserts
that every registered name resolves in each place. Those three also share
their 16-colour ramp between the Neovim `:terminal` palette and the WezTerm
scheme, so a shell inside the editor matches a bare terminal pane exactly.

`azure` is disabled in these themes because subscription display names are
long enough to swamp the prompt; set `disabled = false` in the theme file to opt
back in.

## Updating Configs

1. Edit files under this repo (e.g., `dot_zshrc.tmpl`, `dot_config/nvim/init.lua`).
2. Run `chezmoi apply` to sync changes into `$HOME`.
3. Commit updates with descriptive messages and push to GitHub.

Use `chezmoi diff` to inspect changes before applying, and `chezmoi doctor` to verify templates on new hosts.

## Verifying an Install

`.github/scripts/verify-dotfiles.sh` checks that a bootstrapped machine matches this repository: managed files exist, the platform-specific `~/.zshrc` rendered correctly, core commands resolve, `chezmoi verify` reports no drift, every Starship theme parses, every theme resolves in Starship, WezTerm and Neovim alike, and an interactive Zsh exposes the `theme`/`profile`/`wt` helpers.

```bash
.github/scripts/verify-dotfiles.sh "$PWD"
```

CI runs three jobs on every push and pull request:

- **Validate dotfiles** (`macos-latest`) — Brewfile lint, chezmoi dry-run render, Stylua formatting, and a Neovim plugin sync.
- **Bootstrap on Ubuntu** (`ubuntu-latest`) — runs `./install.sh --minimal` twice (proving idempotency) and then the verification script.
- **Validate on Windows** (`windows-latest`) — generated theme and WezTerm scheme checks, Windows Git and WezTerm config checks, and chezmoi dry-run and template rendering.

## Profiles

- Drop `work` or `personal` into `~/.chezmoi_profile` (not tracked in git) to pick the active configuration; the default remains `personal` when the file is absent.
- Chezmoi exposes the selection to templates as `.profile`, which currently feeds into `CHEZMOI_PROFILE` and optional overrides sourced from `~/.zshrc.<profile>`.
- Use `profile current`, `profile list`, `profile pick`, or `profile <personal|work>` from Zsh to inspect or switch profiles.
- The `profile` helper writes `~/.chezmoi_profile`, updates `CHEZMOI_PROFILE` in the current shell, runs `chezmoi apply` when available, and sends a terminal notification when possible.

## Shell Startup

- nvm and asdf are lazy-loaded to keep startup fast while preserving shims and command behavior.
- Run `zsh-startup-profile` to launch a one-shot profiled shell and print `zprof` output without adding overhead to normal startup.

## License

[MIT License](LICENSE) © Ryan Caldwell. The Kickstart-based Neovim
configuration retains its [separate license](dot_config/nvim/LICENSE.md).

## Private configuration

Normal `chezmoi apply` now clones or fast-forwards the referenced private source
and runs its setup entrypoint afterward. Authenticate GitHub on each machine using
your existing approved method. Existing source changes and unrelated installations
are preserved. Private selections and setup logic stay in the private source.
Public CI skips this integration and uses synthetic local fixtures for its tests.

The earlier manual procedure below is retained pending its separate cleanup; it
is not required for the automatic apply path.

### Earlier manual procedure (superseded)

The canonical skills live in the private [agent-skills repository](https://github.com/RyanJamesCaldwell/agent-skills).
Only `monarch-cli`, `reverse-engineer-anything`, `oura-boros`, and `rex` are selected.
Dotfiles contains the portable linking helper, not copies of the skills or credentials.
It is deliberately **not** an automatic chezmoi external or apply hook: public
bootstrap/CI must not require private GitHub access, and ordinary `chezmoi apply`
must not replace existing skills. `tools/` is already excluded from chezmoi targets.

After agent-skills PR #1 is accepted, on each Mac separately:

1. Authenticate GitHub using that Mac's existing approved method. Clone the private
   repository into a dedicated `~/.local/share/agent-skills` checkout if absent; do not clone over an existing checkout.
2. Check out reviewed commit `45c96e65fe8df468f29b90d79eac4ed4a2825ad2` in a clean
   checkout. The helper rejects other commits, modifications, and untracked files
   (including ignored files). Keep development in `~/code/agent-skills`, not this
   deployment checkout: links reflect later edits to their targets.
3. Run `python3 "$(chezmoi source-path)/tools/link-agent-skills.py"` for a preview.
   If a chosen skill already exists in `~/.agents/skills` or `~/.codex/skills`, stop
   and compare it with the repository. Move any intentionally retired copy to a
   separately chosen backup outside both discovery directories. The helper never
   moves, deletes, or overwrites it for you, even when its contents match.
4. Review the preview, then run the same command with `--apply` to create only the
   four missing links in `~/.agents/skills`. Already-correct links are idempotent.
   Existing unrelated skills remain untouched. Do not also link them under `.codex`.

Repeat this opt-in separately on the 16-inch MBP when ready. This PR does not apply
or sync either machine. Node, Monarch, and Rex still require their own installation;
see the skills repository for prerequisites. Never copy auth files, Oura token files,
Monarch sessions, environment files, or health/financial outputs through dotfiles.

Updates are explicit: review the next skills commit, change the helper's pin in a
PR, then update each clean checkout. Do not use an automatic `git pull`. To roll
back installation, remove only the four symlinks after verifying their targets,
then restore your separately retained originals. Skill-file rollback cannot undo
external actions taken by a CLI or agent while using a skill.
