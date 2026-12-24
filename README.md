# dotfiles

My cross-machine shell + tool configuration, deployed with [GNU stow](https://www.gnu.org/software/stow/). Packages under `config-stow/<pkg>/` symlink into place; the oh-my-zsh material is linked from the top-level `oh-my-zsh-*` directories. Works across Arch, Debian, Fedora and macOS.

**This repo is public.** Machine- and device-specific data (monitor serials, Bluetooth MACs, hostnames) must never be committed here — it lives in the private overlay repo and is pulled in via gitignored `include`s (see [kanshi](#kanshi--monitor-profiles), [niri](#niri--wayland-compositor) and [hypr](#hypr--hyprland-compositor-evaluation-since-2026-08-03)).

## Quick start — `./install.sh`

On a fresh machine, clone to the permanent location, then run the installer:

```sh
mkdir -p "$HOME/src" && git clone https://github.com/mkoester/dotfiles.git "$HOME/src/dotfiles"
cd "$HOME/src/dotfiles" && ./install.sh
```

**After a `git pull`, check [`MIGRATIONS.md`](MIGRATIONS.md).** Re-running `install.sh` applies almost everything, but a few changes need a one-off step per machine in an order that matters — removing something already stowed, or handing a job from one daemon to another. Those are written down there, and an entry stays until every machine has had it. An empty file is the expected steady state.

It detects your distro, installs the base tools, stows the config, sets up oh-my-zsh, and asks a few host-class questions (Wayland desktop? Niri? Quadlet host? Node? Caddy? …) to link only what this machine needs. Niri is its own question, so a desktop that doesn't run it (e.g. a Pi on labwc) is fine. It's **idempotent** — safe to re-run. Preview everything first with:

```sh
./install.sh --dry-run      # print every command instead of running it
./install.sh --reconfigure  # ask every question again, ENTER = the stored answer
./install.sh --yes          # non-interactive: stored answers, No for anything unanswered
```

**Your answers are remembered.** Each question you answer is written back to `workstation-private/<hostname>/host.env` as `DF_<NAME>=1|0`, so the next run stops asking and just re-executes the matching steps. Change your mind with `--reconfigure`, which re-asks everything with the stored answer as the default (`[Y/n]` vs `[y/N]`) so ENTER keeps it. Values are updated in place — comments and any other keys in `host.env` survive, and a commented-out hint line (`#DF_NODE=1`) is **uncommented and set** rather than duplicated further down. Without a `workstation-private` clone next to this repo there is nowhere to save; the run says so and otherwise works normally.

Keep every `DF_*` key present and uncommented in a `host.env` (`_template/host.env` shows the full set) — a commented-out key is not an answer, so the installer prompts for it.

**Answering "no" also undoes that option.** If an earlier run linked an option's zsh snippet (`quadlet.zsh`, `atuin.zsh`, `fnm.zsh`/`pnpm.zsh`, `caddy.zsh`, `golang.zsh`, `ssh-wsl.zsh`, `gita.zsh`, `fresh.zsh`, `lesspipe.zsh`/`bat.zsh`, `auto-notify.zsh`), a later "no" removes the symlink again — so a host that stops being a Quadlet/Node/atuin machine really stops loading those aliases, instead of the question merely being skipped. Only a symlink pointing back into **this** clone is removed; a real file, or a link owned by another clone, is reported and left alone. Packages installed earlier are never uninstalled, and stowed config packages (niri, topgrade, kanshi, …) are not unstowed — use `stow -D` for those by hand.

You can still preseed by hand: `DF_DESKTOP`/`DF_QUADLET`/`DF_NODE`/… = `1`/`0` in `host.env` (`./install.sh --help` lists them all). An **exported** `DF_*` beats the stored answer for that one run and is deliberately *not* saved — `DF_NIRI=0 ./install.sh` is a one-off override, not a decision. `DF_STOW_BACKUP` is never stored either: it is a per-conflict call, not a property of the machine. Everything below is the **manual reference** the installer automates — read it when a step needs doing by hand.

**Layout:** `install.sh` is the 8-step procedure; every helper it uses lives in **`lib.sh`**, which is sourced and does nothing on its own. That split exists so **`./scripts/test`** can source `lib.sh` and drive one function at a time against a fixture — it runs in `mktemp` dirs, touches neither `$HOME` nor the package manager nor the network, and is safe on any machine. Run it after changing anything in `lib.sh` (`-v` lists each case).

---

> **Per-distro commands.** Each install step below is given for **Arch** (`paru`), **Debian** (`apt`), **Fedora** (`dnf`) and **macOS** (`port` and/or `brew`). Pick the one for your system. "Arch" covers CachyOS/EndeavourOS/Manjaro; "Debian" covers Ubuntu/Mint; "Fedora" covers RHEL clones.

## macOS: two package managers, and which one owns what

**Apple silicon:** Homebrew for everything. `DOTFILES_PM=brew`. Skip the rest of this section.

**Intel:** MacPorts for formulae, Homebrew for **casks only**. `DOTFILES_PM=port`.

Homebrew 7.0.0 (2026-09-13) moved Intel macOS to **Tier 3** — CI disabled, no new bottles built, and `brew` itself removed from Intel **on or after 2027-09-01**. Homebrew's own guidance to Intel users is to move to MacPorts. Measured 2026-09-21 against this repo's package set:

- `formulae.brew.sh` lists **no `sequoia` (Intel) bottle for anything here**, and none at any version for `atuin`, `topgrade`, `gh` or `syncthing` — so those are Rust and Go builds from source. The few stale `sonoma` Intel bottles that survive (`git`, `eza`, `bat`, `zoxide`) die at each formula's next version bump, because nothing rebuilds them.
- `packages.macports.org` carries `darwin_24.x86_64` archives for every one of them, plus `darwin_any.noarch` for `stow` and `pipx`.

Two ports compile locally and always will — a licensing rule, not neglect: **`git`** (GPL-2 + OpenSSL) and **`eza`** (EUPL-1.2) may not be redistributed as binaries. Xcode's Command Line Tools already ship a usable `git` if the build is tiresome.

Homebrew stays because the bottle collapse is a **formula** problem. Casks are vendor-built app bundles and are unaffected, and MacPorts packages **no** GUI applications — no Floorp, Firefox, Brave, Signal, Telegram, WhatsApp, VSCodium, or any Nerd Font.

⚠ **Keep Homebrew formula-free on Intel.** `/usr/local/lib` and `/usr/local/include` staying empty is what keeps MacPorts' builds from picking up Homebrew headers, and that failure corrupts *MacPorts'* builds rather than announcing itself. `brew list --formula` should print nothing.

Port names are mostly identical to the formula names. The GNU userland is where they diverge:

| Homebrew formula | MacPorts port |
|---|---|
| `gnu-tar` | `gnutar` |
| `gnu-sed` | `gsed` |
| `gnu-getopt` | `util-linux` (the `getopt` port is obsolete and redirects there) |
| `coreutils`, `grep`, `findutils`, `gawk`, `bash` | same names |

Both install these g-prefixed so they do not shadow the system tools, and both ship a `libexec/gnubin` of unprefixed symlinks — but MacPorts uses **one shared `/opt/local/libexec/gnubin`** where Homebrew gives each formula its own. `oh-my-zsh-custom/macos.zsh` handles both. Do **not** use MacPorts' `+with_default_names` variants: non-default variants are not covered by the prebuilt archives, so they source-build, which defeats the point.

`port` needs `sudo` (`/opt/local` is root-owned by design) and an `xcode-select --install`; full Xcode is not required.

## Fresh CachyOS install — three defaults to fix first

CachyOS ships a few things differently from plain Arch, and all three bite *before* you get to `install.sh`. Do these first on a new machine.

**1. `sshd` is installed but not enabled.** Arch ships `openssh` without starting the daemon:

```sh
sudo systemctl enable --now sshd
```

**2. `ufw` IS enabled, default-deny incoming** — the real difference from plain Arch. Symptom: `ping` works, DNS resolves, and `ssh` **times out**.

```sh
sudo ufw allow ssh/tcp
```

Read the exact failure before blaming the firewall — the four outcomes mean four different things, and only one of them is ufw:

| `ssh` says | Layer | Means |
|---|---|---|
| `Connection timed out` | filtered | Host up, **firewall dropping the SYN** ← this section |
| `Connection refused` | reachable | Host up, **sshd not listening** → step 1 |
| `No route to host` | L3 | Address resolved but nobody answered — host not on the network, or a stale DHCP lease |
| `Name or service not known` | DNS/NSS | Never reached the network at all |

For the last two, note that **`dig` bypasses NSS** — it talks DNS straight to the resolver, while `ssh` and `ping` go through `/etc/nsswitch.conf`. So "`dig` finds it but `ping` doesn't" is a real split, not a contradiction. A `.lan` answer with **TTL 0** is only as fresh as the DHCP lease behind it; when a machine changes OS its old lease can keep resolving to an address nobody holds. Check the router's lease table, which is authoritative, rather than trusting `.lan` DNS.

Two traps when diagnosing this. `systemctl list-units --state=running` **hides firewall units** — they are `Type=oneshot` + `RemainAfterExit=yes`, so they sit in `active (exited)` and the filter reports nothing; ask directly instead:

```sh
systemctl is-enabled ufw firewalld iptables nftables
```

And **IPv4 and IPv6 are separate rulesets**: a `.lan` name usually resolves to both an A and a AAAA record and the resolver hands out the AAAA first, so a v4-only rule leaves the symptom unchanged. A plain port rule like the one above covers both families; a *source-scoped* rule is per-family and needs one per family:

```sh
sudo ufw allow from <lan-v4-cidr> to any port 22 proto tcp
sudo ufw allow from <lan-v6-prefix>::/64 to any port 22 proto tcp
```

The sshd drop-in itself is a per-fleet policy, not part of this repo: mine allows `root` by **password only** (long, random, unique per host — a break-glass account, never a key) and my user by key or password, with a short PIN for `sudo` and `pam_faillock` behind it. The private overlay's server baseline carries the exact drop-in and its checks. Whatever policy you pick, **keep one session open and verify a login from a second one before closing it**, or you lock yourself out of a machine you only reach over the network:

```sh
sudo sshd -t && sudo sshd -T | grep -iE 'passwordauthentication|permitrootlogin|authenticationmethods'
```

**3. The Niri edition drops a shell config into `/etc/skel`, and it blocks `stow`.** Installing Niri as the desktop pulls in a complete Quickshell-based shell (Noctalia), whose `config.kdl` is copied into your home at user creation. `install.sh` then aborts stowing the `niri` package with *"cannot stow … over existing target … since neither a link nor a directory"*. `pacman -Qo` reports **no package owns** the file — it came from `/etc/skel`, so moving it aside is safe and nothing will restore it:

```sh
mv ~/.config/niri/config.kdl ~/.config/niri/config.kdl.cachyos
```

**Never use `stow --adopt` here.** It would pull the distro's config *into this repo*, overwriting the tracked skeleton and silently making the repo carry CachyOS's config. Expect the same collision on any other file dropped via `/etc/skel`.

Also worth knowing before the first reboot: after switching to the tracked niri config the distro shell no longer starts, so the bar and launcher disappear until you enable waybar or spawn the shell yourself from your private overlay. That is expected, not a broken install.

### A new SSH key (any OS)

Same on Linux and macOS. Accept the default path (`~/.ssh/id_ed25519`):

```sh
ssh-keygen -t ed25519 -C "mk@$(hostname -s)"
```

**No passphrase is the convention here**, and it is load-bearing rather than laziness: the `gita-fetch.timer` user unit fetches from the git host on a schedule with no interactive session behind it, so a passphrase would mean running an agent and wiring `SSH_AUTH_SOCK` into the unit (the line is present but commented out for exactly this reason — see [the auto-fetch timer](#periodic-auto-fetch-timer-systemd-user)). Set one only if you also intend to solve that.

Then publish it where it is needed — the second command is what you paste into the git forge's SSH-keys page, which the clones in the next section both need:

```sh
ssh-copy-id <user>@<host>
```
```sh
cat ~/.ssh/id_ed25519.pub
```

## Clone this repository

**Clone location is permanent.** `stow` symlinks point back into the clone, so wherever this lands is where `~/.gitconfig` and friends resolve to forever. `~/src/dotfiles` is the canonical spot — do this first, before installing or running stow.

**One clone per machine, and this is it.** Don't keep a second copy elsewhere to work in: the round trip through *push → pull → stow* is exactly the drift it looks like it prevents. Editors and tooling should point at this path (an editor workspace can reference it without cloning it).

```sh
mkdir -p $HOME/src && git clone https://github.com/mkoester/dotfiles.git $HOME/src/dotfiles
```

or via `ssh`

```sh
mkdir -p $HOME/src && git clone git@github.com:mkoester/dotfiles.git $HOME/src/dotfiles
```

Sharing one clone between several users on a machine puts it in `/home/dotfiles` instead — see [Sharing config with several users](#sharing-config-with-several-users-on-the-same-machine) below, and clone there rather than here.

Everything from here on assumes you are in the repo root:

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}
```

## Install `stow`

### Arch
Use `paru`, like every other Arch step:
```sh
paru -S --needed stow
```
**Direct `pacman` is only for the one machine state where `paru` does not exist yet** — a fresh box where it hasn't been installed. `install.sh` handles this automatically (it falls back only if `have paru` fails), and in practice the fallback never fires: the very next step exits unless paru is present, and CachyOS ships it. If you are on such a box, bootstrap it first:
```sh
sudo pacman -S --needed paru   # the ONLY thing pacman ever installs
paru -S --needed stow
```
### Debian
Bootstrap `nala` first (see [below](#nala-debianubuntu--the-default-not-optional)) — every later Debian step goes through it, exactly as Arch's go through `paru`:
```sh
sudo apt install -y nala   # the ONLY bare-apt call
sudo nala install -y stow
```
### Fedora
```sh
sudo dnf install -y stow
```
### macOS
```sh
sudo port install stow      # MacPorts (Intel) — see § macOS: two package managers
brew install stow           # Homebrew (Apple silicon)
```

## Stow the config files

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}/config-stow && \
stow -t $HOME git && \
cd ..
```

**VS Code is no longer a stow package** (changed 2026-08-23). The fleet runs the *open-source*
build, whose three packagings disagree on the config directory name — `Code - OSS` on Arch,
`VSCodium` for the brew cask and the flatpak — which one stow package cannot express without
duplicating the file. `install.sh` symlinks the single tracked file instead. By hand:

```sh
mkdir -p "$HOME/.config/Code - OSS/User" && \
ln -sfn ${DOTFILES_REPO:-$HOME/src/dotfiles}/config-stow/vscode/settings.json "$HOME/.config/Code - OSS/User/settings.json"
```

On macOS the target is `~/Library/Application Support/VSCodium/User/`. Reasoning for the OSS
build, and the deployment bug the old MS-build path caused, are in
`workstation-private/manifest/README.md` § *Which VS Code*.

**Add `--ignore='\.claude'` to any manual `stow` command in this README if you run Claude Code in this repo.** Claude Code leaves an empty `.claude/.cc-writes/` in every directory it writes to, and git never reports it (empty directories are not tracked) — but stow works on the filesystem and happily symlinks it into the target, e.g. `~/.config/xkb/.claude` → the repo. `install.sh` passes the flag on every package for exactly this reason. Note the pattern carries **no `^…$` anchors**: stow anchors it itself, and `'^\.claude$'` silently matches nothing.

If a target already exists as a **real file** (a hand-written `~/.gitconfig`, say), stow refuses and aborts *every* operation in that run — including the packages that would have succeeded:

```
cannot stow .gitconfig over existing target .gitconfig
  since neither a link nor a directory and --adopt not specified
All operations aborted.
```

Reconcile the two versions by hand first, then delete the local file and re-run. `stow --adopt` does the opposite of what the name suggests — it pulls the local file's *content* into the repo, overwriting what is tracked.

`install.sh` handles this for you: it simulates each package first (`stow --no`), and on a conflict lists the offending targets — with `ls -ld`, so a symlink already owned by another clone is recognizable — and asks whether to move them aside as `<file>.pre-stow-backup`. Declining skips **only that package**; the rest of the run continues, which is the whole point (stow's own abort is per-package, but `set -e` used to make it kill the installer). Preseed the answer with `DF_STOW_BACKUP=1` for an unattended `--yes` run; unset or `0` means "touch nothing, skip the package".

The `git` package carries both `.gitconfig` and `.gitignore_global` (wired up via `core.excludesFile`), so a machine that stowed it before the global ignore existed needs `stow -t $HOME git` re-run once to pick up the new symlink.

The global ignore is deliberately limited to OS and editor scratch — things no repo of mine should have to know about. Build output, dependencies and caches stay in each project's own `.gitignore`, where a rule that hides a file is visible to whoever hits it.

## zsh

Check your current shell: `echo $SHELL` (default) / `ps -p $$` (running).

### Arch
Install `paru` first (see [below](#paru-arch-only)) — the update-os aliases are paru wrappers.
```sh
paru -S --needed zsh zoxide tmux git git-delta curl wget eza sqlite fzf
```
`gitk` ships inside the `git` package here, so it needs no separate entry.
### Debian
```sh
sudo nala install -y zsh zoxide tmux git git-delta gitk curl wget eza fzf
```
`git-delta` is in apt since Debian 13 "trixie" (0.18.x). `eza` needs Debian 13+ / Ubuntu 24.04+; `zoxide` needs Debian 12+ / Ubuntu 22.04+ — on older releases install these from the upstream releases (delta ships a `.deb`) instead of the distro package.
### Fedora
```sh
sudo dnf install -y zsh zoxide tmux git git-delta gitk curl wget eza sqlite fzf
```
### macOS
```sh
sudo port install zsh zoxide tmux git git-delta curl wget eza fzf   # MacPorts (Intel)
brew install zsh zoxide tmux git git-delta curl wget eza fzf        # Homebrew (Apple silicon)
```

### paru (Arch only)

The `update-os` / `s` aliases are `paru` wrappers, so it is **not** optional on Arch. Install it before the packages, since everything below goes through it. CachyOS ships it in its own repo:

```sh
sudo pacman -S --needed paru
```

Everywhere else it comes from the AUR and has to be built once:

```sh
sudo pacman -S --needed base-devel git && \
git clone https://aur.archlinux.org/paru.git $HOME/src/paru && \
cd $HOME/src/paru && makepkg -si
```

**Never call paru with `sudo`** — it escalates on its own and refuses AUR installs when run as root (`can't install AUR package as root`).

### nala (Debian/Ubuntu — the default, not optional)

`nala` is the fleet's apt front-end on **all** apt-based hosts. `install.sh` bootstraps it in step 1 with the single bare-`apt` call, then routes every later install through it:

```sh
sudo apt install -y nala   # the ONLY bare-apt call
sudo nala install git-delta
```

Bare `apt` remains only as a fallback for a distro that doesn't package nala. On Ubuntu 22.04 LTS you may have to [install nala manually](https://gitlab.com/volian/nala/-/wikis/Installation).

### Set zsh as the default shell

- `chsh -s $(which zsh)` — works everywhere, macOS included

  or

- `sudo usermod -s $(which zsh) $(whoami)` — **Linux only** (shadow-utils; macOS has no `usermod`)

`chsh` only accepts shells listed in `/etc/shells`. Distro zsh packages add themselves; neither a Homebrew nor a MacPorts zsh on macOS does, so add it once first:

```sh
echo $(which zsh) | sudo tee -a /etc/shells
```

## oh-my-zsh

Install it ([upstream](https://github.com/ohmyzsh/ohmyzsh#basic-installation)):

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
```

### Machine / user specific settings

The repo is already cloned to `$HOME/src/dotfiles` at the [top of this guide](#clone-this-repository) — there is only ever one clone. The steps below assume you are in its root (`cd ${DOTFILES_REPO:-$HOME/src/dotfiles}`).

#### Sharing config with several users on the same machine

**Linux only** — `groupadd` / `usermod` are shadow-utils and do not exist on macOS, which needs `dscl` / `sysadminctl` instead. (Kept manual — the installer does not automate this.)

This is the one case where the clone does *not* live in `$HOME/src/dotfiles`; skip the clone at the top of the guide and use `/home/dotfiles` throughout.

```sh
CURRENT_USER_NAME=`whoami` && \
SHARED_GROUP="shared_config" && \
sudo groupadd $SHARED_GROUP && \
sudo usermod -a -G $SHARED_GROUP $CURRENT_USER_NAME && \
DOTFILES_REPO="/home/dotfiles" && \
sudo git clone https://github.com/mkoester/dotfiles.git $DOTFILES_REPO && \
sudo chown -R $CURRENT_USER_NAME:$SHARED_GROUP $DOTFILES_REPO && \
sudo chmod 750 $DOTFILES_REPO
```

```sh
DOTFILES_REPO="/home/dotfiles" && \
mv $HOME/.oh-my-zsh/ $DOTFILES_REPO && \
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}/ && \
ln -s `pwd`/.oh-my-zsh/ $HOME/
```

```sh
DOTFILES_REPO="/home/dotfiles" && \
mkdir -p "$HOME/.oh-my-zsh-config" && \
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}/ && \
ln -s `pwd`/oh-my-zsh-config/shared-dotfiles.zsh $HOME/.oh-my-zsh-config/
```

#### Make the `update-os` alias available

Symlink the variant for your package manager:

```sh
# Arch
ln -sf `pwd`/.zshrc-update-os-arch.zsh $HOME/.zshrc-update-os.zsh
# Debian, fallback only (no nala packaged)
ln -sf `pwd`/.zshrc-update-os-apt.zsh $HOME/.zshrc-update-os.zsh
# Debian + nala — the default (also links the nala completion helper)
ln -sf `pwd`/.zshrc-update-os-nala.zsh $HOME/.zshrc-update-os.zsh && \
  mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/nala.zsh $HOME/.oh-my-zsh-custom/
# Fedora
ln -sf `pwd`/.zshrc-update-os-dnf.zsh $HOME/.zshrc-update-os.zsh
# macOS — MacPorts for formulae, Homebrew for casks (Intel)
ln -sf `pwd`/.zshrc-update-os-port.zsh $HOME/.zshrc-update-os.zsh
# macOS — Homebrew for everything (Apple silicon)
ln -sf `pwd`/.zshrc-update-os-brew.zsh $HOME/.zshrc-update-os.zsh
```

Both macOS variants' `update-os` call `brew cu -y -a`, which needs the [`buo/cask-upgrade`](https://github.com/buo/homebrew-cask-upgrade) tap installed once: `brew tap buo/cask-upgrade`. It covers the casks marked `auto_updates` or `version :latest`, which plain `brew upgrade --cask` skips.

### Theme

[powerlevel10k](https://github.com/romkatv/powerlevel10k#oh-my-zsh):

```sh
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k
```

**Font** — Meslo Nerd Font, required for p10k's glyphs and `eza --icons`. `install.sh` does this automatically (step 4); the manual equivalent:

```sh
paru -S --needed ttf-meslo-nerd            # Arch
brew install --cask font-meslo-lg-nerd-font  # macOS — a cask on BOTH Mac managers; MacPorts has no Nerd Font ports
```

On Debian/Fedora there's no clean package — download p10k's MesloLGS NF into the **system** font dir so every user gets it (this is what `install.sh` runs):

```sh
base='https://github.com/romkatv/powerlevel10k-media/raw/master'
sudo mkdir -p /usr/local/share/fonts
sudo wget -q -P /usr/local/share/fonts "$base/MesloLGS%20NF%20Regular.ttf" "$base/MesloLGS%20NF%20Bold.ttf" "$base/MesloLGS%20NF%20Italic.ttf" "$base/MesloLGS%20NF%20Bold%20Italic.ttf"
sudo fc-cache -f
```

Either way, point your terminal emulator's font at **MesloLGS NF** afterward — that part is manual.

### Plugins

```sh
git clone https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting
git clone https://github.com/MichaelAquilina/zsh-you-should-use.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/you-should-use
```

#### auto-notify (optional / desktop only)

needs `notify-send`, which most desktop installs already have:

```sh
paru -S --needed libnotify      # Arch
sudo nala install -y libnotify-bin # Debian
sudo dnf install -y libnotify      # Fedora
```

```sh
git clone https://github.com/MichaelAquilina/zsh-auto-notify.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/auto-notify && \
mkdir -p $HOME/.oh-my-zsh-plugins-optional && ln -sf `pwd`/oh-my-zsh-plugins-optional/auto-notify.zsh $HOME/.oh-my-zsh-plugins-optional/ && \
mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/auto-notify.zsh $HOME/.oh-my-zsh-custom/
```

The `AUTO_NOTIFY_IGNORE` list in `auto-notify.zsh` references `btop` and `tldr`; install those too if you use them (both optional, in every distro's repos as `btop` / `tldr`).

### Set up oh-my-zsh

make the config files `.zshrc` and `.p10k.zsh` available in your home directory

```sh
mkdir -p $HOME/.oh-my-zsh-config && \
[ ! -L $HOME/.zshrc ] || rm $HOME/.zshrc && [ ! -f $HOME/.zshrc ] || mv $HOME/.zshrc $HOME/.zshrc-manual-backup && \
[ ! -L $HOME/.p10k.zsh ] || rm $HOME/.p10k.zsh && [ ! -f $HOME/.p10k.zsh ] || mv $HOME/.p10k.zsh $HOME/.p10k-manual-backup.zsh && \
ln -sf `pwd`/oh-my-zsh-config/you-should-use.zsh $HOME/.oh-my-zsh-config/ && \
ln -sf `pwd`/.zshrc $HOME/ && \
ln -sf `pwd`/.p10k.zsh $HOME/
```

Two things this block gets right, both learned the hard way:

- The `mkdir -p` is load-bearing. `.oh-my-zsh-config` used to be created only by the optional multi-user section, so skipping that made the first `ln` fail — and since the whole block is one `&&` chain, `.zshrc` and `.p10k.zsh` were then never linked at all.
- The `ln -sf` (not `ln -s`) makes it **re-runnable**. Plain `ln -s` fails with "File exists" on a second run, but the `rm` earlier in the chain has *already deleted* the `.zshrc` symlink by then — so the abort left you with no `.zshrc` whatsoever. `-f` replaces instead of failing.

A real (non-symlink) `.zshrc` is moved to `.zshrc-manual-backup` first, so a fresh oh-my-zsh install never loses its generated file.

### Why there are separate config / custom directories

oh-my-zsh reads most of its knobs (`ZSH_DISABLE_COMPFIX`, `zstyle ':omz:update'`, per-plugin settings) **while it loads**, and applies your `plugins=(…)` list at that same moment. A setting made *after* `source $ZSH/oh-my-zsh.sh` is simply too late — compinit has already run, the plugins are already loaded. But aliases, functions and `PATH` are the opposite: they want to load **last**, so they win over anything oh-my-zsh or a plugin defined.

One directory can't be both "before" and "after" oh-my-zsh, so `.zshrc` sources three, at three points around that single `source` line:

| linked into | sourced | for |
|---|---|---|
| `~/.oh-my-zsh-config/` | **before** oh-my-zsh | vars & `zstyle` it reads as it loads (compfix, update mode, plugin config) |
| `~/.oh-my-zsh-plugins-optional/` | after `plugins=(…)`, still before oh-my-zsh | appending to the `plugins` array |
| `~/.oh-my-zsh-custom/` | **after** oh-my-zsh | aliases, functions, `PATH` — things that must override |

All three are `[ -d ]`-guarded, so a directory you never create is simply skipped. The split is load-order, not taste: it is why `config` and `custom` can't be merged (they sit on opposite sides of that `source` line), while `config` and `plugins-optional` *could* (both are "before").

**The repo mirrors the targets one-to-one.** A file's repo directory *is* its link target — `oh-my-zsh-config/foo.zsh` links into `~/.oh-my-zsh-config/`, and so on. So the repo layout tells you when each file loads; the catalog's "link into" column just restates the path.

### Catalog

Nothing links itself. Each file needs its own `ln -sf`, and only on the machines it applies to — which is why a fresh machine does not automatically match an old one. `install.sh` automates this via its host-class questions; to link one by hand the shape is always:

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles} && \
mkdir -p $HOME/.oh-my-zsh-custom && \
ln -sf `pwd`/oh-my-zsh-custom/pnpm.zsh $HOME/.oh-my-zsh-custom/
```

| file in repo | link into | what it does | when |
|---|---|---|---|
| `oh-my-zsh-config/you-should-use.zsh` | `.oh-my-zsh-config` | you-should-use settings | always — part of [set up oh-my-zsh](#set-up-oh-my-zsh) |
| `oh-my-zsh-config/ssh-wsl.zsh` | `.oh-my-zsh-config` | routes `ssh`/`ssh-add` through the Windows `.exe`s | WSL only |
| `oh-my-zsh-config/zsh-disable-compfix.zsh` | `.oh-my-zsh-config` | `ZSH_DISABLE_COMPFIX` — skips the insecure-directory check | shared/group-writable clone |
| `oh-my-zsh-config/omz-no_automatic_updates.zsh` | `.oh-my-zsh-config` | disables oh-my-zsh self-update | everywhere — topgrade's `shell` step drives omz updates |
| `oh-my-zsh-config/shared-dotfiles.zsh` | `.oh-my-zsh-config` | `create_new_user_with_shared_config()` | shared multi-user machines |
| `oh-my-zsh-plugins-optional/auto-notify.zsh` | `.oh-my-zsh-plugins-optional` | adds `auto-notify` to `plugins` | desktops |
| `oh-my-zsh-plugins-optional/golang.zsh` | `.oh-my-zsh-plugins-optional` | adds the omz `golang` plugin | Go machines |
| `oh-my-zsh-custom/auto-notify.zsh` | `.oh-my-zsh-custom` | `AUTO_NOTIFY_IGNORE` for long-running commands (`btop`, `tldr`, …) | with the plugin above |
| `oh-my-zsh-custom/bat.zsh` | `.oh-my-zsh-custom` | `alias bat='batcat'` | Debian only |
| `oh-my-zsh-custom/brew-path.zsh` | `.oh-my-zsh-custom` | puts `~/homebrew/bin` on `PATH` | Homebrew installed under `$HOME` |
| `oh-my-zsh-custom/caddy.zsh` | `.oh-my-zsh-custom` | `caddyedit`/`caddyfmt`/`caddyvalidate`/`caddyreload` | hosts running [Caddy](#caddy-hosts) |
| `oh-my-zsh-custom/fnm.zsh` | `.oh-my-zsh-custom` | `fnm env --use-on-cd` | [Node machines](#node-machines-fnm--pnpm) |
| `oh-my-zsh-custom/forge.zsh` | `.oh-my-zsh-custom` | cached `gh`/`glab` completions | [dev machines](#dev-machines-gh--glab) |
| `oh-my-zsh-custom/agent-cli.zsh` | `.oh-my-zsh-custom` | `~/.local/bin` on `PATH` for `agy`/`codex` | [dev machines](#dev-machines-gh--glab) |
| `oh-my-zsh-custom/fresh.zsh` | `.oh-my-zsh-custom` | points `EDITOR`/`VISUAL` at `fresh` | see [fresh](#fresh--terminal-editor) |
| `oh-my-zsh-custom/gita.zsh` | `.oh-my-zsh-custom` | `gitad`/`gitaw`/`gitar`/`gitap`/`gital` | see [gita](#gita--multi-repo-git-overview--auto-fetch) |
| `oh-my-zsh-custom/lesspipe.zsh` | `.oh-my-zsh-custom` | `LESSOPEN` | see [lesspipe](#lesspipe) |
| `oh-my-zsh-custom/nala.zsh` | `.oh-my-zsh-custom` | completion setup, `~/.zfunc` on `fpath` | Debian + nala |
| `oh-my-zsh-custom/pnpm.zsh` | `.oh-my-zsh-custom` | `PNPM_HOME`, `p*` aliases, completion | [Node machines](#node-machines-fnm--pnpm) |
| `oh-my-zsh-custom/atuin.zsh` | `.oh-my-zsh-custom` | `atuin init zsh` — synced shell history | see [atuin](#atuin--shell-history-sync) |
| `oh-my-zsh-custom/quadlet.zsh` | `.oh-my-zsh-custom` | `qctl`/`qlog`/`qexec`/… Podman-quadlet helpers | see [quadlet hosts](#quadlet-hosts-server-side) |
| `oh-my-zsh-custom/transfer.zsh` | `.oh-my-zsh-custom` | `rcopy`/`rmove SRC... DEST` — rsync with progress; picks `-a`/`-z` per target, `rmove` removes emptied source dirs | always (`install.sh` links it) |

## Node machines (fnm + pnpm)

`fnm.zsh` and `pnpm.zsh` assume the tools are installed. Install them, then link the catalog rows:

```sh
paru -S --needed fnm pnpm    # Arch
brew install fnm pnpm        # macOS (Homebrew)
sudo port install fnm pnpm   # macOS (MacPorts)
```

On Debian/Fedora there is no distro package — install [fnm](https://github.com/Schniz/fnm#installation) and [pnpm](https://pnpm.io/installation) from upstream.

## git + delta

`config-stow/git/.gitconfig` makes [delta](https://github.com/dandavison/delta) the pager on every host: **side-by-side in the terminal, line-by-line in lazygit** (`config-stow/lazygit`, stowed on `DF_DEV` machines).

The terminal-only options (`side-by-side`, `navigate`) sit in a delta **feature** called `terminal`, not directly in `[delta]`. That is the whole mechanism: a key set directly in `[delta]` cannot be switched off per call (delta has no `--no-side-by-side`, and `--features` does not override such a key), but `--features=lazygit` *replaces* the feature list, so lazygit gets line-by-line. Ad hoc: `DELTA_FEATURES=lazygit git diff` gives you line-by-line once.

⚠ **Testing a delta config with `GIT_CONFIG_GLOBAL` tests nothing** — delta ignores it and reads `~/.gitconfig`. Point `HOME` at a scratch directory instead.

## dev machines (gh + glab)

The two git-forge CLIs: [`gh`](https://cli.github.com) for GitHub and [`glab`](https://gitlab.com/gitlab-org/cli) for GitLab. `install.sh`'s **"Dev machine?"** question (`DF_DEV`) installs both and links `forge.zsh`.

Its own question rather than part of `DF_NODE`: *writes JavaScript* and *files issues / creates repos* are different machine classes — the NAS is the standing counter-example (Node yes, forge CLIs no).

When `DF_DEV=1`, `install.sh` also installs Codex's shared `workspace-write` policy as **`/etc/codex/config.toml`** (from `system/codex/`, copied as root): approval on request, shell network disabled, temporary directories excluded, the OKF vault as the additional writable root, and the vault's hooks. It is Codex's *system* layer, not a stowed `~/.codex/config.toml`, because Codex writes that user file itself (project trust, hook hashes) — stowed, every write dirtied this repo. The user file stays machine-local and untracked, holding the model and trusted projects. Codex merges the layers per key, but **an array in the user file replaces the shared one whole**, so don't repeat shared keys there — `writable_roots` in particular.

```sh
paru -S github-cli glab          # brew: gh glab
gh auth login                    # GitHub
glab auth login --hostname "$GITLAB_HOST"   # scope: api
glab config set telemetry false -g          # defaults to ON and phones gitlab.com
```

Notes worth knowing before debugging an auth problem:

- **`GITLAB_HOST` is set from the private repo**, not from here — this repo is public and the self-hosted GitLab's hostname is not. It lives in `workstation-private/shared/shell.env`, which `host-env.zsh` sources into every interactive shell (and `install.sh` sources for its own run, so both see the same value).
- **It is load-bearing.** glab's built-in default host is `gitlab.com` (`glab config get host`), and glab reads the host from the git remote **only when run inside a repo**. Every out-of-repo call — `glab repo create`, `glab api`, `glab issue list -R …` — goes to gitlab.com without it, which fails looking like an auth problem rather than a wrong-host problem.
- **`api` scope is enough.** `write_repository` is not needed because git runs over SSH; that scope is only for HTTPS git.
- **Tokens go to the OS keyring**, not a config file. Nothing on disk holds a credential, so a non-interactive context (timer, hook, script) has none unless given one another way.
- Completions are **cached** under `$ZSH_CACHE_DIR/completions` rather than `eval`'d per shell (~40 ms each), and regenerate when the cached file is older than the binary — so a package upgrade refreshes them without intervention.

`DF_DEV` also installs the **Python libraries my own CLI tools import** — requests, numpy, beautifulsoup4, python-dotenv:

```sh
paru -S python-requests python-numpy python-beautifulsoup4 python-dotenv
```

They are installed rather than left to a per-repo venv because their absence hard-fails: the tool dies on `import requests`, and so does its unit test suite, which then reports an import error where a result should be. On Arch a `pip install` is not the fallback it looks like either — PEP 668 marks the system Python externally-managed, so the distro package is the only system-wide route.

The names are **not** guessable across managers, and two of them are traps (verified 2026-09-28 against each manager's own index): Debian calls beautifulsoup4 `python3-bs4`, and MacPorts calls python-dotenv `py313-python-dotenv`. Homebrew packages only numpy — requests and beautifulsoup4 are no longer formulae — so on an Apple-silicon Mac `install.sh` says so and leaves it to a venv.

## topgrade — update everything

[topgrade](https://github.com/topgrade-rs/topgrade) is a one-shot "update everything" umbrella — a **superset** of the `update-os` / `s` paru aliases. Where `update-os` is a paru wrapper (system packages only, the fast daily pass), topgrade also sweeps the globals paru never sees: pnpm global packages, rustup, cargo, flatpak, and so on. Its `system` step just calls paru, so running one or the other never double-works; keep both.

The `config-stow/topgrade/` package carries `topgrade.toml`, symlinked to `~/.config`:

```sh
paru -S topgrade    # in extra
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}/config-stow && stow -t $HOME/.config topgrade && cd ..
```

Then `topgrade` (all steps), `topgrade --dry-run` (preview), or `topgrade only pnpm` (one step).

**It replaced the `sys_upgrade` alias on 2026-08-19.** That alias chained `update-os && update-dotfiles && <5 × git pull in $ZSH_CUSTOM> && omz update`; every part of it is now a topgrade step — `system` (paru), `shell` (`~/.oh-my-zsh/tools/upgrade.sh`), and a scoped `git_repos` step. The five `update-omz-*` aliases went with it; `update-dotfiles` stayed, since it is useful on its own.

The `git_repos` step is deliberately **scoped**, not general: `pull_predefined = false` plus an explicit `repos` list means it pulls the dotfiles repo and everything under `~/.oh-my-zsh/custom/{plugins,themes}/` — and nothing else, so it never competes with `gita-fetch.timer` over project repos. Those plugin globs are load-bearing and easy to think redundant: topgrade's oh-my-zsh step collects the `$ZSH_CUSTOM` repos and then **never pulls them**, and `tools/upgrade.sh` does not touch them either, so without the globs the plugins would silently stop updating.

Note on pnpm: topgrade's built-in `pnpm` step runs `pnpm update -g` — **global packages only**. It does *not* bump the pnpm **binary** (the `corepack use pnpm@X` nag). On an Arch box pnpm is the pacman package, so the `system` step (paru) upgrades it and the nag clears itself. Only if pnpm is corepack-managed do you need the commented `[commands]` self-bump line in `topgrade.toml`.

## Caddy hosts

`caddy.zsh` wraps `caddy fmt`/`validate` and `systemctl reload caddy`, so it needs Caddy present:

```sh
paru -S --needed caddy       # Arch
sudo nala install -y caddy   # Debian (see caddyserver.com for the apt repo)
sudo dnf install -y caddy    # Fedora
```

## lesspipe

```sh
LESSPIPE_VERSION="v2.12" && \
mkdir -p $HOME/src && \
cd $HOME/src && \
git clone https://github.com/wofr06/lesspipe.git && \
cd lesspipe && git checkout $LESSPIPE_VERSION && ./configure && make && sudo make install
```

Then link the helper:

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles} && \
mkdir -p $HOME/.oh-my-zsh-custom && \
ln -sf `pwd`/oh-my-zsh-custom/lesspipe.zsh $HOME/.oh-my-zsh-custom/
```

Optional tools lesspipe shells out to:

```sh
paru -S --needed 7zip unrar cabextract bat          # Arch (p7zip is named 7zip here)
sudo nala install -y p7zip-full unrar-free cabextract bat # Debian
sudo dnf install 7zip unrar cabextract bat             # Fedora 43+ (unrar here is the free unrar-free build)
brew install p7zip cabextract bat             # macOS (Homebrew) — no `unrar` formula
sudo port install p7zip cabextract bat        # macOS (MacPorts)
```

Debian ships the binary as `batcat` (the name `bat` collides with another package), which is what `oh-my-zsh-custom/bat.zsh` exists for — symlink it **on Debian only**:

```sh
mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/bat.zsh $HOME/.oh-my-zsh-custom/
```

Fedora 43 and 44 ship `7zip` (it obsoletes `p7zip-plugins`), and Fedora 44 no longer ships `p7zip` at all, so a `p7zip` install there fails with "No match" (checked against Fedora's package index, 2026-11-08). (Fedora 42 and older can't be checked there: mdapi answers `400` for any release past end of life.)

## fresh — terminal editor

[fresh](https://github.com/sinelaw/fresh) is a Rust terminal IDE with the UX of a GUI editor: standard keybindings (`Ctrl+S`/`Ctrl+F`/`Ctrl+Z`), mouse support, a command palette, LSP, and multi-GB file handling. GPL-2.0. **The package is `fresh-editor`, the binary is `fresh`.**

```sh
paru -S --needed fresh-editor-bin      # Arch, prebuilt (fresh-editor builds from source)
brew install fresh-editor              # macOS (Homebrew only — MacPorts has no such port)
cargo install --locked fresh-editor    # anywhere with a Rust toolchain
```

Debian `.deb` and Fedora `.rpm` packages are on the [releases page](https://github.com/sinelaw/fresh/releases), plus a Flatpak and an AppImage.

Shell integration:

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles} && \
mkdir -p $HOME/.oh-my-zsh-custom && \
ln -sf `pwd`/oh-my-zsh-custom/fresh.zsh $HOME/.oh-my-zsh-custom/
```

That sets `EDITOR`/`VISUAL` to fresh — link it only where fresh is actually installed, or every `$EDITOR` call (`git commit`, `sudoedit`, …) breaks. `nano` stays plain `nano -c` from `.zshrc`.

## kate — GUI editor for config files (`DF_DESKTOP`)

[kate](https://apps.kde.org/kate/) is installed on every desktop machine as the **GUI** editor for JSON/YAML/TOML, alongside `fresh` in the terminal. Package name is `kate` on all three Linux branches — Arch `extra`, Debian, Fedora — so unlike ghostty there is no per-distro guessing. Not installed on macOS: this exists for the xdg MIME association below, which macOS has no equivalent of.

Why kate rather than something smaller: for these formats the only features that actually help are code folding, bracket matching and JSON/YAML validation, and it is the lightest thing in the repos that has all three. (If folding or error markers don't show up, check **Settings → Configure Kate → Plugins** for the LSP client.) FeatherPad and gnome-text-editor are lighter but are plain text editors; there is **no maintained structured/tree-view JSON editor packaged for Linux** — the nearest thing, Black Fennec on Flathub, is still 0.12 and last saw a release in November 2024.

### `.json` opens in kate, not in a browser

`install.sh` runs, once per install:

```sh
xdg-mime default org.kde.kate.desktop application/json
```

Measured on a fresh-ish machine 2026-09-30, `application/json` resolved to **`firefox.desktop`** — so double-clicking any `.json` file opened a browser tab — while `text/plain` resolved to `fresh.desktop`, a `Terminal=true` entry, i.e. a terminal editor launched by a GUI click.

**Only `application/json` is redirected, on purpose.** `.yaml` and `.toml` have no MIME type of their own in shared-mime-info here — both probe as `text/plain`:

```sh
xdg-mime query filetype some.yaml     # -> text/plain
```

so the only way to catch them with one line would be to claim `text/plain` for kate, which takes plain text away from `fresh`. Giving YAML and TOML their own handler needs per-format types registered via a `~/.local/share/mime` XML rule; that is a separate change, not a longer argument list. Check what a machine currently does with:

```sh
xdg-mime query default application/json    # want: org.kde.kate.desktop
xdg-mime query default text/plain          # want: fresh.desktop
grep -E 'application/json|text/plain' ~/.config/mimeapps.list
```

⚠ **`~/.config/mimeapps.list` is deliberately NOT a stow package.** Desktop apps rewrite that file themselves every time you use "Open with", so a symlink into this repo would collect churn from every such click and offer it to git. The idempotent `xdg-mime` call is the tracked half; the file stays local.

⚠ **`xdg-mime default` validates nothing.** Given a name that isn't installed — a typo, or `kate.desktop` where the package ships `org.kde.kate.desktop` — it writes that name into `mimeapps.list` and exits 0. The association then silently does nothing, and `xdg-mime query default` reads back the name you typed, so the obvious verification agrees with you. That is why `set_mime_default` in `lib.sh` checks the desktop entry exists first, and warns instead of writing.

### Images open in swayimg

Photo and screenshot types (`jpeg png gif webp avif heif jxl bmp`) go to **`swayimg.desktop`**. It replaced feh (X11-only, so it ran through XWayland). `image/tiff` and SVG are left as they are. The `config-stow/swayimg` package (stowed on `DF_DESKTOP` machines) changes a few defaults: `imagelist.adjacent = true`, so opening one file from Nautilus also loads the rest of its folder; **Left/Right switch images** instead of moving the image (PgUp/PgDn still work too); keypad `+` zooms in; and **the mouse wheel zooms** while Ctrl+wheel pans, the reverse of the default. The default scale `optimal` already fits large images to the window. The full defaults are in `/usr/share/swayimg/example.lua`.

```sh
xdg-mime query default image/jpeg    # want: swayimg.desktop
```

## gita — multi-repo git overview + auto-fetch

[gita](https://github.com/nosarthur/gita) shows the status of all git repos across every `~/Projects/workspace_*` on one screen. The `oh-my-zsh-custom/gita.zsh` helpers (auto-sourced) add `gitad`/`gitaw`/`gitar`, plus `gitap`/`gital` (`gita push`/`pull` minus the up-to-date repos) (the `gitaw` live view uses `watch`, part of procps and usually already present); the `config-stow/gita/` package puts `gitaw-panel` + `gita-legend` in `~/.local/bin`; the `systemd-user` stow package runs a periodic `gita fetch` timer.

Install via pipx (Arch names it `python-pipx`, everyone else `pipx`):

```sh
paru -S --needed python-pipx     # Arch
sudo dnf install -y pipx         # Fedora
sudo nala install -y pipx        # Debian
brew install pipx                # macOS (Homebrew)
sudo port install pipx           # macOS (MacPorts)
```

```sh
cd ${DOTFILES_REPO:-$HOME/src/dotfiles} && \
pipx install gita && \
mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/gita.zsh $HOME/.oh-my-zsh-custom/
```

```sh
mkdir -p $HOME/.local/bin
cd ${DOTFILES_REPO:-$HOME/src/dotfiles}/config-stow && stow --ignore='\.claude' -t $HOME gita && cd ..
```

The symlink is what makes the helpers "auto-sourced" — `.zshrc` sources every `*.zsh` it finds under `~/.oh-my-zsh-custom/`, but nothing puts the file there for you. Open a new shell (or `exec zsh`) to pick them up.

Register everything with `gitar` — `~/src`, the okf vault, every workspace, and whatever else sits in `~/Projects`:

```sh
gitar
```

It issues **one path per `gita add`** (the multi-path form of `-a` crashes, upstream `auto_group` bug). The okf vault is handled explicitly because it lives at `~/Projects/okf`, outside the `workspace_*` glob, so it would otherwise be missed on every fresh machine. See [Rebuilding the groups](#rebuilding-the-groups) for the resulting order and for what gitar removes before it adds.

Day-to-day: `gitad` (repos with changes), `gitaw` (live-refreshing, grouped by workspace via `gita ll -g`), `gita ll` (all).

### The `gitaw` panel

`gitaw` renders each frame with `~/.local/bin/gitaw-panel` — a real script, not a zsh function, because `watch` runs its command through `sh -c` and would never see a function:

```
── claude ────────────────────────── as of 14:23 (6h ago) ──
  5h     ████████░░░░░░░░░░░░  42%  resets 17:39 (in 2h 13m)
  week   ██████████████░░░░░░  71%  resets Wed 00:22 (in 2d 3h)
  extra  ███░░░░░░░░░░░░░░░░░  13%  3.93 / 30.00 EUR
── repos ───────────────────────────────────────────────────
  * unstaged   + staged   $ stashed   ? untracked
  ↑ to push    ↓ to pull    ⇕ diverged   ∅ no remote

workspace_homelab:
   dotfiles   main   [?]   install.sh: … (11 minutes ago)
```

The symbol legend comes from `gita-legend`, so anything else that renders a gita listing can reuse it instead of keeping its own copy (my fzf repo-picker puts it in the footer) — one definition, two renderings, no drift. It lives in this repo precisely because this is the one cloned on every machine.

**Where the Claude figures come from.** Two caches, newest wins:

| source | written by |
|---|---|
| `~/.claude.json` → `cachedUsageUtilization` | Claude Code, **only when you run `/usage`** |
| `$XDG_CACHE_HOME/gitaw/usage.json` | this panel |

Claude Code's copy is not kept current by ordinary use: a session making dozens of API calls left it **7 h stale**, and only `/usage` moved it. So when the newest copy is older than **5 min** (the same throttle Claude Code applies to its own writes), the panel fetches `GET https://api.anthropic.com/api/oauth/usage` — the endpoint `/usage` itself calls — using the OAuth token from `~/.claude/.credentials.json`. The response is shaped identically to the cached object, so the renderer cannot tell the two apart.

It **never writes anything Claude Code owns**, and it **cannot renew the token** — that is Claude Code's job, so after a long stretch without running Claude the token expires and fetching stops. That is a fallback, not a failure: an expired token, a missing network, an unwritable cache dir or a changed payload all fall back to whatever cached value exists, with the rule still printing the true age. Worst case is exactly the read-only behaviour this had before. A failed attempt is stamped (`lastTryMs`) so a run of failures cannot turn a one-second refresh loop into a request flood; an expired token is detected locally and costs no round-trip at all.

`as of HH:MM (Nm ago)` in the rule is therefore the honest answer either way — if it starts climbing past a few minutes, fetching is failing and the numbers are Claude Code's last `/usage`. Once a window's reset time has passed its percentage describes a window that no longer exists, so the row is dimmed and labelled `figure is stale` rather than showing a reassuring-looking number.

Every part degrades on its own: without `python3`, without any cached figures, or without `gita-legend`, that block is simply omitted and the repo list still renders.

**Codex figures** come from Codex's App Server `account/rateLimits/read` method, using the local
Codex login without reading or copying its credentials. `gitaw-codex-usage` caches the response
for five minutes because `watch` redraws the panel every second; failed refreshes keep the last
snapshot and are also rate-limited. The bars show **remaining** usage (`100 - usedPercent`) for
the primary and secondary Codex windows, with the server-provided reset timestamps. If Codex is
not installed, logged in, or able to refresh, the block is omitted when there is no cached data.

### Rebuilding the groups

`gita add` is **add-only**: it skips repos already in `~/.config/gita/repos.csv` ("No new repos found!"), and a repo's group is assigned only as a side effect of *adding* it. So an add-only `gitar` could neither re-group a registered repo nor forget one whose directory is gone — on an established machine it was a pure no-op.

`gitar` therefore **unregisters first, then re-adds**. It is safe to re-run at any time and is the single command for "make gita match the disk":

```sh
gitar
gita group ll   # verify: one row per group
```

Only repos whose path is under `~/src` or `~/Projects` are dropped. **Anything registered outside those two roots keeps its registration, its group and its position** — which is the whole reason this is not `gita clear`, and it is why `gita clear` should not be reached for. (Per-repo flags/colors are lost for the repos gitar touches, exactly as with `gita clear`; none are set here.)

Groups come out in the order they are added, and that order *is* the order `gita ll -g` and `gitaw` print:

| # | group | source |
|---|---|---|
| 1 | `okf` | the vault, which sits outside the `workspace_*` glob |
| 2 | `workspace_*` | one group per workspace, nested members included |
| 3 | `src` | `~/src` — the stow clones (`dotfiles`, `workstation-private`) |
| 4 | `Projects` | everything else directly in `~/Projects`, added one repo per call |

Add order carries two meanings at once:

- **Group order is file order, and gita has no reorder command** — so the only lever is the order of the `gita add` calls. okf goes first because nothing collides with its name, which buys its position for free and keeps gitar a plain sequence of adds with no fix-up pass.
- **The first repo to claim a basename keeps it** (later ones are disambiguated by prefixing the parent). This used to be the *reason* `~/src` sat below the workspaces: `~/src` and `workspace_homelab` both held `dotfiles` and `workstation-private`, and adding the workspaces first kept the short names for the clones being edited. **Since 2026-08-08 there is one clone of each, in `~/src`**, so nothing collides and they take the short names. The order is unchanged — it now fixes display position only.

Also worth knowing: **a repo whose directory has been deleted is dropped silently.** gita validates paths on read, so such a ghost sits in `repos.csv` but is absent from the registry gita acts on — `gita rm` even refuses it by name. gitar skips those explicitly, and the rewrite that follows drops their lines anyway.

Re-running is safe but not byte-stable: `gita add -a` walks the filesystem in `glob` order, so member order *within* a group and line order in `repos.csv` shuffle between runs. Group order, group membership and every repo name are stable.

Non-repo directories in `~/Projects` are named and skipped rather than handed to gita, which would only say "Nothing to add".

`gita clear` also drops per-repo flags and colors — we set none, so this is lossless.

Why it matters: `gita add -a` **appends** a group row rather than merging into an existing one, so registering a repo into a workspace that already has a group leaves *two* rows with the same name in `groups.csv`. The parse is last-row-wins, so the group silently shrinks to whatever was added last, and `gita ll -g` quietly stops showing the rest while plain `gita ll` looks fine (hit 2026-07-16: `workspace_homelab` collapsed to just `Workstation-Documentation`).

Two related quirks, both expected — not breakage:

- `gita add -a <dir>` registers `<dir>` **itself** when it's a repo, so each thin workspace repo shows up inside its own group next to its members. `gita group rmrepo` can remove it, but the repo then vanishes from `gita ll -g` entirely and the next rebuild re-adds it anyway.
- Two repos resolving to the same name are disambiguated by parent dir (`workspace_home/workspace_home`). Treat that as a **red flag** — it usually means a stray duplicate clone, not a naming clash.

### Periodic auto-fetch timer (systemd user)

Fetches all registered repos every 5 min so `gita ll`'s ahead/behind counts stay fresh — fetch only, never pull.

```sh
cd config-stow && \
mkdir -p $HOME/.config/systemd/user && \
stow --no-folding -t $HOME/.config systemd-user && \
cd ..
systemctl --user daemon-reload && \
systemctl --user enable --now gita-fetch.timer
```

> **`--no-folding` is required, not optional.** This package now contains a drop-in directory (`systemd/user/waybar.service.d/`, see [waybar](#waybar--supervised-restart)). Plain `stow` "folds" a directory that doesn't yet exist on the target into a **single symlink** (`~/.config/systemd/user/waybar.service.d` → the package dir) — and **systemd does not traverse a symlinked `.d` drop-in directory**, so the override is silently ignored (`systemctl --user show waybar.service -p DropInPaths` comes back empty and `Restart` stays at the shipped `on-failure`). `--no-folding` makes stow create a **real** directory and symlink `override.conf` *inside* it, which systemd does read. If you already stowed without it, re-do the package: `stow -D -t $HOME/.config systemd-user && stow --no-folding -t $HOME/.config systemd-user`, then `systemctl --user daemon-reload`.

Verify, and check for SSH-auth failures on private remotes:

```sh
systemctl --user list-timers gita-fetch.timer
journalctl --user -u gita-fetch.service -n 30 --no-pager
```

A user timer does not inherit your login ssh-agent. If the log shows `Permission denied` on SSH remotes, set `SSH_AUTH_SOCK` in `config-stow/systemd-user/systemd/user/gita-fetch.service` (match `echo $SSH_AUTH_SOCK`), then `systemctl --user daemon-reload && systemctl --user restart gita-fetch.timer`. HTTPS remotes fetch regardless.

## atuin — shell history sync

[atuin](https://atuin.sh) replaces the shell history with a synced, searchable database, backed by my self-hosted [quadlet-atuin](https://github.com/mkoester/quadlet-atuin) server. `atuin.zsh` runs `atuin init zsh` (guarded by a `command -v` check, so linking it on a machine without atuin is harmless).

Install atuin:

```sh
paru -S --needed atuin       # Arch
brew install atuin           # macOS (Homebrew)
sudo port install atuin      # macOS (MacPorts) — no Intel bottle exists, so this is the only
                             #   route that isn't a full Rust build
sudo nala install -y atuin   # Debian 13+ (trixie) — packaged, on the system PATH
curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh -s -- --no-modify-path  # Fedora / older / anywhere
```

> **Why `--no-modify-path`, and the version caveat.** The upstream installer drops atuin in `~/.atuin/bin` and appends a PATH line to `~/.zshrc` — which is a **symlink into this repo**, so without `--no-modify-path` it silently edits the *tracked* `.zshrc`; `atuin.zsh` adds `~/.atuin/bin` to PATH instead. On Debian, `apt`'s atuin lags upstream (e.g. 18.6.1 vs 18.13.x) — **fine for a fresh install** (it syncs across the version gap; the newer migrations back kv/daemon features the old client doesn't use), so the package is used there. What is *not* fine is **downgrading a client after a newer one has run on the same box**: the newer binary migrates the local DB and the older one then can't open it (`migration … was previously applied but is missing`). That's a *local* DB downgrade, not a server break — fix by running the current client, and **do not delete `records.db`** (the sync source of truth) except on a throwaway box with no sync configured.

Link the shell integration:

```sh
mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/atuin.zsh $HOME/.oh-my-zsh-custom/
```

**The server address is private**, so the client `config.toml` (which holds `sync_address`) is **not** tracked in this public repo — it lives in `workstation-private/shared/atuin/config.toml` and the installer symlinks it to `~/.config/atuin/config.toml`. Set `sync_address` there to your real domain. (A TOML config can't be split like the kanshi/niri skeletons, and the address must stay out of public git, so the whole file is private.)

Then, **once per machine** (secret — never in a repo):

```sh
atuin register -u <user> -e <email>   # first machine; or `atuin login -u <user>` on the rest
atuin import auto                     # seed from the existing shell history
atuin sync
```

`atuin sync` runs automatically after commands (`auto_sync`); the daemon is off by default, so sync happens in-shell. If you later enable the atuin daemon, keep `sync_address` in `config.toml` (the daemon doesn't read the shell environment).

**Ctrl-R hides the `(cd ~/repo && ga … && gcmsg …)` commit hand-overs.** atuin has no setting that hides commands from search only — `history_filter` and `cwd_filter` stop them being *recorded*. So `atuin.zsh` rebinds Ctrl-R to open with `!(cd ` already in the query (fuzzy syntax: "doesn't contain `(cd`"); the commands stay in history, and deleting the token shows everything. It needs `search_mode = fuzzy` (the default). Separately, `.zshrc` trims leading/trailing newlines from any paste that contains one, so an over-selected copy no longer lands in history as `^J(cd …`.

## quadlet hosts (server-side)

`oh-my-zsh-custom/quadlet.zsh` wraps the repetitive commands for managing rootless-Podman [quadlet](https://github.com/mkoester?tab=repositories&q=quadlet) services, each of which runs as a dedicated user. It collapses the invariant `sudo -u <svc> XDG_RUNTIME_DIR=/run/user/$(id -u <svc>) systemctl --user …` prefix into `qctl`/`qreload`/`qlog`/`qexec`/`qplog`/`qupdate`/`qvalidate`/`qsh`/`qpodman`. On top of those, the helpers below cover what every `quadlet-*` README repeats. `<svc>` tab-completes from the service users, which are the lingering users with a home under `/var/lib`.

| Command | Does |
|---|---|
| `qls` | every service's units and timers |
| `qsetup <svc> [repo-url]` | user (unless it exists), linger, clone to `~<svc>/quadlet-<svc>`, `*.override.env` from its template where missing, `qlink` |
| `qlink <svc>` | (re)link the repo's `*.container/*.network/*.env` and `*.service/*.timer` into place; idempotent |
| `qbackup-init <svc>` | `/var/backups/<svc>` (`2750`, `backup-readers`), link + enable `<svc>-backup.timer` |
| `qpull <svc>` | `git pull --ff-only`, `qlink`, generator check, `daemon-reload`. It never restarts anything |

**Server-side only** — link it on the quadlet *host*, never on the workstation; the functions run privileged commands against local service users. The installer's "Quadlet host?" question does this. Its source of truth is the `quadlet-my-guidelines` Operations section — keep the two in sync. To link by hand:

```sh
mkdir -p $HOME/.oh-my-zsh-custom && ln -sf `pwd`/oh-my-zsh-custom/quadlet.zsh $HOME/.oh-my-zsh-custom/
```

## kanshi — monitor profiles

The `arandr` + `autorandr` replacement for Wayland: named output profiles, switched from a keybind with `kanshictl switch <profile>`, and auto-applied on hotplug.

```sh
paru -S --needed kanshi      # Arch
```

```sh
cd config-stow && stow -t $HOME/.config kanshi && cd ..
```

**Machine-specific profiles go in `config.d/` — not in this repo.** The tracked `config-stow/kanshi/kanshi/config` is a generic skeleton using connector names only. Real per-machine profiles go in `config.d/`, which is gitignored and pulled in by the skeleton's `include ~/.config/kanshi/config.d/*`:

```sh
niri msg outputs                             # real names, modes, make/model/serial
$EDITOR ~/.config/kanshi/config.d/local.conf # same syntax; tried before same-named skeleton ones
```

Keep `"Make Model Serial"` matching for `config.d/` only. It's the robust form — connector names are non-deterministic with multiple GPUs or thunderbolt docks — but serials are hardware identifiers and must not land in a public repo. These per-machine profiles live in the private overlay repo; `install.sh` symlinks them in from there. Because stow links the whole `kanshi` directory, files dropped in `config.d/` appear in `~/.config/kanshi/config.d/` automatically.

Enable it:

```sh
systemctl --user enable --now kanshi.service
```

If the package ships no unit (`pacman -Ql kanshi | grep systemd`), fall back to `spawn-at-startup "kanshi"` in the Niri config. `kanshictl status` shows the live profile; `kanshictl reload` re-reads the config. On Hyprland, SUPER+P opens `hypr-monitors --fzf`, which lists the profiles, marks the live one `● active` (from `kanshictl status`) and starts the cursor on it.

**kanshi forgets a `switch` on the next output change**: it re-applies the first profile matching the connected screens. A monitor whose input is on AUTO drops hot-plug while it scans for signal, so turning it off undid the pick within seconds (2026-12-06). So SUPER+P and SUPER+ALT+D/S go through `hypr-monitors --switch <name>`, which remembers the pick in `$XDG_RUNTIME_DIR/hypr-monitors.choice`. A profile opts in to restoring it with `exec $HOME/.local/bin/hypr-monitors --restore &`. Only mkTuxedoCachy's profiles do so far; add the line on any machine with the same symptom. Match outputs by `"Make Model Serial"` (a `*` glob for a missing serial), never by connector: connector names follow driver probe order and can change between boots.

**A 4K panel behind an HDMI switch shows no picture at 60 Hz until the link is renegotiated.** `hypr-hdmi-resync [OUTPUT]` drops the output to 30 Hz, keeps its live position and scale, waits 20 s (`--hold`) and restores it with `hyprctl reload`. It refuses a rate the panel does not list and checks the rate after each step, because Hyprland silently ignores a mode the panel does not offer.

**Closing a laptop lid with the internal panel off needs no config.** logind's default `HandleLidSwitchDocked=ignore` applies whenever an external connector is connected *and enabled* (`/sys/class/drm/card*-*/{status,enabled}`), which is exactly the state a profile with the internal panel disabled leaves. Confirmed on a laptop with two externals (2026-11-17): lid closed, no suspend. Only an undocked lid close suspends.

**Do not also install `nwg-displays`.** It writes `~/.config/niri/monitor.kdl`, and the resulting Niri config reload discards every transient change kanshi applied.

## keyboard layout — Caps-Lock → umlauts (xkb)

The `config-stow/xkb/` package carries custom keymaps that repurpose **Caps-Lock as a Level-3 modifier** for the German umlauts (Caps + `A`/`O`/`U`/`S` → ä/ö/ü/ß). Several base variants (one per physical keyboard type), all generic and free of hardware identifiers, so they're tracked for **all machines** and stowed on any `DF_DESKTOP` machine — the files just need to be on disk; a machine picks one (or none) in its compositor config:

```sh
cd config-stow && stow -t $HOME xkb && cd ..
# → ~/.config/xkb/{keymap-*.xkb, symbols/custom}, ~/.local/bin/xkbfind
```

- `keymap-us.xkb` — `us(altgr-intl)` base + the umlaut remaps.
- `keymap-gb.xkb` — `gb` base + the same remaps.
- `keymap-us-mac.xkb` — `us(mac)` base (Apple ANSI, e.g. a MacBook's built-in board) + the same remaps; Option keeps the rest of the Mac level 3.
- `keymap-us-mac-iso.xkb` — `us(mac-iso)` base (Apple "English, ABC, ISO": ISO shape, Shift+3 = #, § top left, ` beside left Shift) + the same remaps.
- `keymap-gb-mac.xkb` — `gb(mac)` base (Apple UK ISO: Shift+3 = £, # on Option+3) + the same remaps.

- `symbols/custom` — an alternative `Mode_switch` variant on the XKB search path (`setxkbmap -I ~/.config/xkb custom`); kept for reference, not used by the compositor path.

**Telling the two Apple ISO boards apart:** they differ visibly only on the `3` key — `#` printed → `us-mac-iso`, `£` → `gb-mac`. tecla's picture of either looks right at a glance.

**Which variant — or none — is a per-machine choice, made in that machine's private `hypr/local.lua`** in `workstation-private` (alongside its real monitor block and Bluetooth binds), because it depends on the machine's *physical* keyboard:

```lua
hl.config({
    input = { kb_file = os.getenv("HOME") .. "/.config/xkb/keymap-us.xkb" },   -- US board → keymap-us
})
```

A machine with **two different boards** sets the default above and overrides one by device name — `hl.device({ name = "apple-inc.-apple-keyboard", kb_file = … })` (names from `hyprctl devices`; a name matching nothing is silently ignored, so keep the default on the more common board). mkMac2014 does this.

On the niri fallback the same choice goes in `local.kdl`: `input { keyboard { xkb { file "~/.config/xkb/keymap-us.xkb" } } }`.

The remaps are position-based (`A`/`O`/`U`/`S`), so the umlauts work on any QWERTY board, but the **base** decides the punctuation: use `keymap-us.xkb` on a US keyboard, `keymap-gb.xkb` on a GB one (the `-mac` twins for Apple keyboards) (otherwise `@ " # ~ \ | £` won't match the keycaps). A machine with a **native German keyboard needs none** — just omit the block. `scripts/test` compiles every `keymap-*.xkb` and checks Caps+A → ä, so a new one is covered by dropping it in.

### Finding and previewing a layout — `xkbfind` + `tecla`

`xkbfind` turns `xkbcli list` into one line per model, layout and option. Terms are ANDed, case-insensitive, and match **whole words** (`-s` for substrings, `-k layout|model|option` to narrow, `-H` to drop the header line for piping):

```sh
xkbfind -k layout de          # every German layout, incl. Swiss/Austrian via their `de` brief
xkbfind de nodeadkeys         # →  layout  de  nodeadkeys  German (no dead keys)  brief=de …
xkbfind -k option caps        # what Caps Lock can be remapped to
```

Columns 2 and 3 are the **layout** and **variant**, which is exactly what [`tecla`](https://gitlab.gnome.org/GNOME/tecla) (`paru -S tecla`) takes as `layout+variant`. Look up the name with `xkbfind`, then draw the keyboard to compare it with the keycaps:

```sh
tecla de+nodeadkeys           # one window per layout, so open several side by side
tecla gb & tecla us           # e.g. "is this board GB or US?" — compare the  @ " # \ |  keys
tecla                         # no argument: follows the live session keymap
```

Same names go into a compositor without a keymap file (Hyprland `kb_layout` / `kb_variant`). Neither tool changes the session layout. To *type-test* one, `sudo xkbcli interactive-evdev --layout de --variant nodeadkeys --short` prints what each key produces (root, or the `input` group, for `/dev/input`).

### Setting up another keyboard — the procedure

How mkMac2014's two Apple boards were matched (2026-10-07); repeat it per keyboard. The order matters: **identify from the keycaps, not from a picture.**

1. **Read the board itself.** Three tells settle most cases:
   - **Shape** — a key between left Shift and `Z` means **ISO**; none means **ANSI**.
   - **The `3` key** — `#` above it is US-family, `£` is UK. On Apple ISO boards this is the *only* visible difference between ABC ISO (`us(mac-iso)`) and UK (`gb(mac)`).
   - **The `2` key and top-left key** — `@` vs `"` on Shift+2; `` ` `` vs `§` top left. Apple boards also have Option/Command where a PC has Alt/Win.
2. **List candidates** — `xkbfind -k layout macintosh`, `xkbfind -k layout gb`, `xkbfind -k layout en` (whole-word match, so short codes work).
3. **Compare in tecla** — `tecla us+mac-iso & tecla gb+mac`. Use it for *symbols* only: tecla always draws the `pc105` model, so **every layout gets the ISO extra key**, and there is no Fn key on any of them. A layout can look right at a glance and still be wrong on one key — `gb+mac` passed this step for a board whose `3` shows `#`.
4. **Pick or make a keymap.** If a `keymap-*.xkb` above fits, use it. Otherwise copy the closest one, change only the `include "pc+<layout>(<variant>)+inet(evdev)"` line and its comment, and check the tell keys offline before deploying:
   ```sh
   xkbcli how-to-type --keymap=config-stow/xkb/.config/xkb/keymap-NEW.xkb '#'   # which key + level
   ./scripts/test                                                                # compiles + Caps+A → ä
   ```
5. **Wire it up** in that machine's `workstation-private/<host>/hypr/local.lua`: the `kb_file` default goes on the most-used board, and every other board gets an `hl.device` override. Device names come from `hyprctl devices`. **One physical keyboard can be several devices** — mkMac2014's external board is `…-apple-keyboard` *and* `…-apple-keyboard-1`, and naming only the first changed nothing — so name all of them (a loop is fine). A name that matches nothing is silently ignored. Without a session (an SSH login, an agent sandbox), `grep -A0 'N: Name' /proc/bus/input/devices` lists the kernel names; it shows how many devices a board is, and the Hyprland name is that name lowercased with spaces as `-`. A name derived that way is a guess until `hyprctl devices` shows it. Validate offline with `Hyprland --verify-config` (recipe in the homelab workspace, `Workstation-Documentation/desktop/hyprland-dms-handoff.md`).
6. **Deploy and confirm per device**, not just by typing on one board:
   ```sh
   stow -R -t ~ -d ~/src/dotfiles/config-stow xkb && hyprctl reload
   hyprctl -j devices | jq -r '.keyboards[] | "\(.name)\t\(.active_keymap)"'
   ```
   then type the tell keys (Shift+2, Shift+3, top-left, Caps+A) on each board.

Untested so far: some Apple ISO boards report `§` and `` ` `` swapped (the kernel's `hid_apple` `iso_layout` parameter). mkMac2014's external board was not checked for it specifically; if a board does, the fix belongs in the kernel parameter, not in a keymap.

## niri — Wayland compositor

The `config-stow/niri/` package tracks a **public skeleton** Niri config plus the helper script. niri itself (and waybar, below) are assumed installed on a desktop machine:

```sh
paru -S --needed niri waybar   # Arch (elsewhere: per each project's own install docs)
```

```sh
mkdir -p $HOME/.config/niri $HOME/.local/bin && \
cd config-stow && stow -t $HOME niri && cd ..
```

This links:

- `~/.config/niri/config.kdl` — the tracked skeleton: generic keybinds, the kanshi switch binds (`Mod+Shift+D` docked / `Mod+Shift+S` solo), and the Firefox-placement bind (`Mod+Shift+O`). It **omits** `spawn-sh-at-startup "waybar"` on purpose — waybar runs under its supervised unit (see [waybar](#waybar--supervised-restart)), so spawning it here too would give you two bars.
- `~/.local/bin/place-firefox-windows.sh` — re-homes restored single-profile Firefox windows onto workspaces by title (an i3-`assign` equivalent; see the Workstation-Documentation rationale).

**Machine- and device-specific overrides go in `~/.config/niri/local.kdl`**, `include`d (optionally) by the skeleton so it wins: real `output` blocks, a custom xkb keymap path, and Bluetooth quick-connect binds (which carry hardware MACs). It's gitignored here and supplied per-machine by the private overlay repo — same pattern as kanshi's `config.d/`.

### ydotool (input injection)

For Wayland input injection (Stream Deck / macros), the `systemd-user` package ships a `ydotoold.service`. It needs a udev rule for `/dev/uinput` (root, so **not** stow-managed):

```sh
echo 'KERNEL=="uinput", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"' | \
  sudo tee /etc/udev/rules.d/99-uinput.rules
sudo usermod -aG input "$USER"    # then re-login
systemctl --user enable --now ydotoold.service
```

## hypr — Hyprland compositor (evaluation, since 2026-08-03)

The `config-stow/hypr/` package tracks a **public skeleton** Hyprland config, in the same skeleton + private-overlay shape as niri above. It exists because niri cannot produce the i3 workspace layout (numbered workspaces first, named ones after) — see Workstation-Documentation `desktop/niri-workspaces.md` and `desktop/wm-comparison.md`. It is a **separate install question from `DF_NIRI`**, so a machine can carry both configs and choose the session at the greeter; nothing about the niri setup is disturbed.

```sh
paru -S --needed hyprland xdg-desktop-portal-hyprland   # Arch
```

```sh
mkdir -p $HOME/.config/hypr && \
cd config-stow && stow -t $HOME hypr && cd ..
```

This links `~/.config/hypr/hyprland.lua` — binds deliberately mirroring the niri skeleton (`Mod+Return` terminal, `Mod+Q` close, `Mod+<n>` workspaces, `Mod+Ctrl+<n>` move, the kanshi switch binds), plus the two things the move is *for*: a **`persistent` named workspace** that does not steal a low index, and **`layout = "scrolling"` on a single workspace** so scrolling can be tried without committing the whole desktop to it.

**The config language is Lua, not hyprlang.** hyprlang is deprecated since Hyprland 0.55; 0.56.1 still falls back to a legacy parser when no `.lua` exists, but that branch is already deleted upstream. Anything you copy from a tutorial written in `hyprland.conf` syntax needs translating.

**Validate before logging in** — it runs offline, no session required:

```sh
Hyprland --verify-config -c ~/.config/hypr/hyprland.lua
```

It catches syntax errors, unknown config keys, type errors and calls to API functions that do not exist. It does **not** catch well-typed wrong values — an out-of-range number, a bogus enum, a layout name that doesn't exist and a rule referencing an undeclared workspace all pass as `config ok` (measured 2026-08-03). See `desktop/wm-comparison.md`.

**Machine-specific overrides go in `~/.config/hypr/local.lua`**, `require`d last by the skeleton so it wins: the real monitor block, the xkb keymap path, per-machine binds. (The shell is *not* one of them — DMS is spawned by the common skeleton, see below.) Supplied per-machine by the private overlay repo and symlinked in by `install.sh`. A machine without one still boots — the require is wrapped in `pcall`, and a missing overlay only logs a line.

## dms — DankMaterialShell

The Quickshell-based desktop shell: bar, launcher, notifications, settings GUI, **and a polkit agent** (which is why nothing else spawns one — only one agent may register per subject).

**Its own install question, `DF_DMS`, not part of `DF_HYPR`.** DMS ships a niri flavour as well as a Hyprland one, so "which shell" and "which compositor" are separate axes: a niri machine can adopt DMS without Hyprland, and a Hyprland machine can skip it.

The question still comes *after* the compositor questions, because DMS needs one to run under but no longer pulls one in. The package was **renamed `dux-shell` at 2.0.0** (in **`extra`**, not the AUR); it Provides `dms-shell` and Replaces `dms-shell` and the old `dms-shell-hyprland` / `dms-shell-niri` metapackages, so an upgrade swaps it in by itself. **Install it by the new name:** CachyOS's `cachyos` repo still carries a stale literal `dms-shell`, and `paru -S dms-shell` picks that package and aborts with *"dms-shell and dux-shell are in conflict"* — answer `n` there. The binary is still `dms`, the user unit still `dms.service`.

```sh
paru -S --needed dux-shell     # the compositor comes from the DF_HYPR / DF_NIRI steps
```

**Nothing here is stowed.** The ownership rule for this setup is *tracked = hand-written, untracked = GUI-written*: `hyprland.lua` is common and public, `local.lua` is per-machine and private, and `~/.config/hypr/dms/*.lua` is machine-local and **untracked**, written by `dms setup` and by the DMS Settings GUI (Shortcuts / Displays / Theme / Window Rules). Nothing DMS writes is a symlink into a repo, so it can never dirty a tracked file or silently replace a stow link. `install.sh` only creates the directory.

Deploy the fragments yourself, in a **TTY** — they prompt for compositor and terminal:

```sh
dms setup binds && dms setup colors && dms setup layout && dms setup cursor
```
```sh
dms setup windowrules && dms setup outputs
```

**Never run plain `dms setup`** — it wants to write `hyprland.lua` itself, which here is the tracked stow symlink. Only the per-fragment subcommands are safe; they touch nothing but `~/.config/hypr/dms/`. `dms setup alttab` exists too but is **niri-only**.

`dms setup outputs` is included even though monitors are per-machine: `local.lua` loads later and wins, so pinning a monitor there still beats the fragment, while the DMS Displays page can still configure outputs `local.lua` does not pin (an external screen, say).

DMS is started from the compositor (`hl.on("hyprland.start", …)`), **not** via the shipped `dms.service` systemd unit: that unit is `WantedBy`/`Requisite` `graphical-session.target`, and plain Hyprland without uwsm never reaches that target — only `niri-session` does. Spawning it from the compositor works on both.

## Screen lock and idle — DMS owns both (hyprlock retired 2026-09-22)

There is **nothing to install and nothing to stow**. The lock screen is DMS's own, raised by its `SUPER+ALT+L` bind (`dms ipc call lock lock`) and by its idle timers.

**Fingerprint unlock is one setting**: `enableFprint` in `workstation-private/shared/dms/base.json`. DMS then runs a separate fprintd PAM channel **in parallel with the password prompt**, so the lock listens for a finger from the moment it appears — you just touch the sensor. `dms auth sync -t` writes and maintains `/etc/pam.d/dankshell` for it; don't hand-write that file. The setting is gated on `fprint.available`, so it is inert on a machine with no reader and therefore safe in the fleet-wide baseline rather than a per-host overlay. The deployed `settings.json` is `0444`, so the Settings GUI applies a toggle live but never persists it — change `base.json` and re-deploy.

**`sudo` is a separate stack and stays a manual per-machine edit** — `auth sufficient pam_fprintd.so` ahead of `include system-auth` in `/etc/pam.d/sudo`. Nothing in this repo manages `/etc/pam.d/`, and **working `sudo` proves nothing about the lock screen**: it is the one file that carries its own fprintd line.

**Idle timings are DMS settings too** — `acLockTimeout`, `acPostLockMonitorTimeout`, `acSuspendTimeout` and the `battery*` counterparts, split base/laptop in `shared/dms/`. No unit to enable, and **never add a second idle daemon**: two of them fight over the session lock, which is how `mkMac2014` was locked out three times on 2026-07-30.

**What was removed, and why it could go.** `config-stow/hyprlock/`, `swayidle-laptop.service`, `swayidle-desktop.service` and `screen-blank.sh`. hyprlock was chosen over swaylock on 2026-07-30 for exactly one property: it drives fprintd over D-Bus **itself** instead of waiting for a keystroke to start a PAM conversation ([swaylock#61](https://github.com/swaywm/swaylock/issues/61), where an `--early-pam` flag was proposed and never implemented). DMS reaches the same behaviour through PAM, so the reason to keep a second locker is gone. Verified on `mkDesktop` (2026-09-22) and `mkMac2014` (2026-09-21).

**The Pi 500 is unaffected.** It runs labwc with Pi OS's own patched swaylock and keeps the empty-Enter-then-swipe workaround; it never used any of the removed files, and hyprlock is not packaged for Debian/arm64 anyway.

**Removing them from a machine that already has them is not automatic** — they were stow symlinks, and stow decides what to unlink from the *package contents*, so a `stow -D` after the files are gone silently does nothing and leaves a dangling symlink. Order matters:

```sh
cd ~/src/dotfiles/config-stow && stow -D -t "$HOME" hyprlock   # BEFORE pulling the deletion
systemctl --user disable --now swayidle-laptop.service swayidle-desktop.service
rm -f ~/.config/systemd/user/swayidle-laptop.service \
      ~/.config/systemd/user/swayidle-desktop.service \
      ~/.config/systemd/user/screen-blank.sh
systemctl --user daemon-reload
paru -Rns hyprlock swayidle
```

If the deletion is already pulled, `rm` the four symlinks by hand — that is all `stow -D` would have done.

## terminals — ghostty (default), kitty, alacritty, foot

One stow package, three terminal emulators, stowed together under `DF_DESKTOP`:

```sh
cd config-stow && stow -t $HOME terminals && cd ..
```

| | Config | Role |
|---|---|---|
| **ghostty** | `~/.config/ghostty/config` | **default since 2026-08-10** — what `hyprland.lua`'s `term`, niri's `MOD+RETURN` and the three class-pinned launchers spawn |
| **kitty** | `~/.config/kitty/kitty.conf` | fallback |
| **alacritty** | `~/.config/alacritty/alacritty.toml` | previous default, kept working |
| **foot** | `~/.config/foot/foot.ini` | CPU-rendered, uses no VRAM: for when a game fills the GPU (`foot herdr`). Installed by hand, not by `install.sh`. Colours are ghostty's built-in defaults, not Nord |

**Why one package and not several**, against this repo's usual one-package-per-tool habit: these are alternatives of the same thing, kept deliberately consistent (MesloLGS Nerd Font, the same clipboard keys; kitty and alacritty use Nord, but ghostty sets no theme and runs on its built-in colours, which foot copies) so that a fallback is actually usable when reached. Their configs live in separate directories, so stow folds them with no conflict. **A fallback you have to configure before you can use it is not a fallback.**

Tracked only since 2026-08-10. Before that all three were hand-made on `mkDell` and synced nowhere, so every other machine got a terminal with none of the keybinds and none of the font — the same silent-divergence failure that got herdr's `config.toml` tracked.

**Expect a stow conflict on `mkDell` and any machine with hand-made configs.** That is `DF_STOW_BACKUP`'s job (moves them aside as `*.pre-stow-backup`); diff the backup afterwards in case it carried a local tweak.

### Font — use the full name

`MesloLGS Nerd Font`, from `ttf-meslo-nerd`. **Not `MesloLGS NF`**, the abbreviation powerlevel10k's own docs use: it does not resolve here and silently falls back to Noto Sans. A wrong font name never errors, so check any change with `fc-match "<name>"` and confirm the family it echoes back is the one you asked for.

### Clipboard keys

Configured in ghostty and kitty (not alacritty, which cannot do the first one):

- **Ctrl+C** copies when there is a selection, otherwise falls through to the application. ghostty: `keybind = performable:ctrl+c=copy_to_clipboard` — a keybind *prefix*, not an action, so it is invisible to `ghostty +list-actions`. kitty: `map ctrl+c copy_or_noop`.
- **Ctrl+V** pastes, **unconditionally** — no conditional form exists in any terminal, because paste can always be performed. Costs vim's blockwise-visual; `Ctrl+Q` still gives you `quoted-insert` in zsh and bash.
- **Middle-click** pastes inside mouse-grabbing TUIs (herdr) in **kitty only**, via `mouse_map middle release grabbed,ungrabbed paste_from_selection`. In ghostty and alacritty use **shift+middle-click**.

Full comparison incl. the window-class trap that forced the `mk.*` class renames: `Workstation-Documentation/desktop/terminal-emulator-comparison.md`.

## flatpak + Flathub — under `DF_DESKTOP`

Every `DF_DESKTOP` machine installs `flatpak` and registers the official Flathub remote:

```sh
sudo flatpak remote-add --if-not-exists --system flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

Not a preference — several desktop apps on this fleet have **no distro package in their current version**. ZapZap (the WhatsApp client) ships 7.4 on Flathub against 7.2 in the AUR, and Threema Desktop 2.0 has no distro package at all — only Flathub (formerly Threema AG's own flatpak repo, now end-of-life).

Three decisions worth not re-litigating:

- **System remote, not `--user`.** Vendor install instructions are bare `flatpak install --from …` lines that resolve against the *system* installation — Threema's old one was exactly that. A `--user` remote leaves those failing with a "no remote" error that reads like a broken URL rather than a wrong scope.
- **`--if-not-exists`** is what makes a re-run a no-op instead of an error, so this is safe on every subsequent `install.sh` run.
- **Not on `brew`.** macOS has no flatpak; the branch is skipped rather than guessed at.

The `have flatpak` guard around the remote-add is deliberately **not** redundant with the `pm_install` above it: under `--dry-run` nothing is installed, so without the `DRYRUN` arm the preview would silently omit the step. Verified with the control — `DF_DESKTOP=0 ./install.sh --dry-run --yes` prints no flatpak line at all, which is what proves the gating is real rather than the grep merely finding the string.

## messengers — Signal, Telegram, WhatsApp, Threema (`DF_MESSENGERS`)

Its own host-class question, **not** part of `DF_DESKTOP`. A desktop machine is not automatically a machine that wants four Electron/WebEngine apps — the Pi 500 is the standing counter-example, exactly like `mknas1` is for `DF_DEV` ("writes JavaScript" ≠ "files issues").

| App | Source on Arch | Why |
|---|---|---|
| **Signal** | `signal-desktop` (`extra`) | official native client; repo version tracks upstream releases 1:1 |
| **Telegram** | `telegram-desktop` (`extra` / `cachyos-extra-v3`) | official native client, same |
| **WhatsApp** | flatpak `com.rtosta.zapzap` | **no native client exists** — ZapZap wraps WhatsApp Web and is the most actively maintained of several wrappers |
| **Threema** | flatpak `ch.threema.threema-desktop` (Flathub) | **no native client exists**; Threema AG's own repo is end-of-life |

Three things worth not re-deriving:

- **ZapZap comes from Flathub even on Arch**, against this repo's prefer-the-distro-package habit: Flathub carried 7.4 against the AUR's 7.2 as of 2026-08-11, and the AUR build has a single maintainer. Avoid `wasistlos` entirely — still in the AUR, **archived upstream** since Oct 2024.
- **Threema Desktop 2.0, not the Flathub `ch.threema.threema-web-desktop`.** The latter is the old Threema-Web-in-Electron, now in maintenance mode, and needs the phone online and reachable. Desktop 2.0 is multi-device (works with the phone off), open source, and on Flathub since late 2026. Threema AG's own repo (`releases.threema.ch`, branch `master`) is end-of-life — flatpak warns about it on every update and it gets no new builds — so a machine installed before then migrates once (`MIGRATIONS.md`). It is labelled beta and limited to two linked computers.
- **On apt/dnf all four come from Flathub.** `telegram-desktop` is packaged there but `signal-desktop` is not (Signal ships its own apt repo), and a guessed package name fails as "not found" rather than as "add the vendor repo" — the same reasoning as ghostty under `DF_DESKTOP`.

### macOS (casks) is a genuinely different branch, not a translation

These stay **casks on both Mac package managers** — MacPorts packages none of them, so `install.sh` routes them through `lib.sh`'s `cask_install` rather than a `$PM` arm. Cask names checked against `formulae.brew.sh`, 2026-08-11:

```sh
brew install --cask signal telegram whatsapp
```

| | macOS | vs Linux |
|---|---|---|
| **WhatsApp** | `whatsapp` — **official native Meta client** | no native client exists at all; Linux gets the ZapZap wrapper |
| **Telegram** | `telegram` — the native Swift app (macos.telegram.org, v12.9) | `telegram-desktop`, the cross-platform Qt build (v7.0.9) |
| **Signal** | `signal` | `signal-desktop`, same app and version |
| **Threema** | **no cask** — DMG by hand | flatpak from Flathub |

Two traps:

- **`telegram` and `telegram-desktop` are both casks.** On macOS you want `telegram`; picking the familiar Linux name silently gets you the Qt build instead of the native one.
- **The `threema` cask is 1.2.50** — the same legacy Threema-Web-in-Electron rejected above. `threema-desktop` and `threema-beta` do not exist (checked). Threema Desktop 2.0 ships as a DMG in separate Intel and Apple Silicon builds, so `install.sh` prints the URL and the right build for `uname -m` rather than hardcoding a vendor download that would break silently. Installing the cask would also put that machine on a *different* Threema from the rest of the fleet.

On Hyprland the four are pinned to a `chat` workspace and arranged as a 2×2 grid by `SUPER+ALT+M` — see the `hypr` section.

## waybar — supervised restart

Waybar crashes around output add/remove (hotplug, docking, `kanshictl switch`, monitor blanking) — an upstream GTK bug ([Waybar #3400](https://github.com/Alexays/Waybar/issues/3400)). Niri's `spawn-sh-at-startup "waybar"` doesn't supervise it, so a crash means the bar stays gone. The fix is the unit waybar already ships, plus a drop-in.

The drop-in rides along in the **`systemd-user`** package (stow it per the gita-fetch section above — **with `--no-folding`**, or systemd silently ignores the drop-in; see the note there), and upgrades `/usr/lib/systemd/user/waybar.service` to `Restart=always` with the start rate limit disabled — otherwise a burst of crashes during one docking event trips the limit and the bar stays dead regardless.

```sh
systemctl --user daemon-reload && \
systemctl --user enable --now waybar.service
```

Then **ensure `spawn-sh-at-startup "waybar"` is absent** from `~/.config/niri/config.kdl` (the tracked skeleton already omits it) — otherwise the unit and Niri each start a bar and you get two.

Verify the drop-in took effect, and watch for crashes:

```sh
systemctl --user show waybar.service -p DropInPaths -p Restart -p StartLimitIntervalUSec
journalctl --user -u waybar.service -f
```

Expect `Restart=always`, `StartLimitIntervalUSec=0`, and `DropInPaths=` listing the `override.conf`. An **empty `DropInPaths`** with `Restart=on-failure` is the folding trap above — the drop-in dir got stowed as a symlink; re-stow with `--no-folding`.

This also restores logging: the old `~/.config/waybar/waybar.sh` / `scripts/waybar-restart.sh` piped waybar's output to `/dev/null`, which is why crashes left no journal trace. Under the unit, `systemctl --user restart waybar` replaces both scripts.
