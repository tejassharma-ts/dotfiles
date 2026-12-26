# dotfiles

My Debian + Sway setup. [Rosé Pine](https://rosepinetheme.com) (main) everywhere, Comic Mono, and a pile of small scripts that glue the workflow together.

Only the core of the workflow lives here: the window manager, bar, launcher, terminal, shell and the scripts I bind to keys. App-specific configs (browsers and so on) stay out. My Neovim config has [its own repo](https://github.com/tejassharma-ts/nvim).

## Current Setup

![Sway desktop in Rosé Pine with a purple illustrated wallpaper. Waybar across the top: workspaces, temperature, memory, CPU, clock, date, wifi, bluetooth, power profile, volume, brightness, battery and a power button](.github/setup.jpg)

## What's inside

| Path | What it does |
|---|---|
| `.config/sway` | Window manager: keybinds, gaps, zen mode, night light, window picker |
| `.config/waybar` | Status bar with scripts for wifi, bluetooth, battery, volume, brightness and theme switching |
| `.config/rofi` | Launcher plus power, wifi and bluetooth menus |
| `.config/dunst` | Notifications |
| `.config/swaylock` | Lock screen |
| `.config/kitty` | Terminal, with tab/split keybinds under `ctrl+s` |
| `zsh`, `.config/zsh` | Shell, prompt, git helpers and per-repo git account switching |
| `.config/fzf`, `.config/yazi`, `.config/lazygit`, `.config/git` | CLI tools |
| `.config/gtk-3.0`, `.config/gtk-4.0` | GTK theme and cursor |
| `.config/systemd/user` | Battery-low alert, and a sound that plays when the charger is plugged in |
| `setup.sh`, `setup` | Installs everything on a new Debian machine |
| `.local/bin` | Scripts: screenshots, audio output switch, project launcher, wallpaper picker, clipboard history and more |

## Install

For Debian 13 on a 64-bit Intel/AMD computer:

```bash
sudo apt install git
git clone https://github.com/tejassharma-ts/dotfiles.git ~/github/dotfiles
cd ~/github/dotfiles
./setup.sh
```

It installs the programs, fonts and themes, and links these configs into place with [GNU Stow](https://www.gnu.org/software/stow/). Stow refuses to overwrite existing files, so move any configs it complains about first. When it finishes, it lists the few things left to do by hand.

For Arch Linux, use the script in `arch` instead:

```bash
sudo pacman -S --needed git
git clone https://github.com/tejassharma-ts/dotfiles.git ~/github/dotfiles
cd ~/github/dotfiles/arch
./setup.sh
```

Run only some steps with `./setup.sh fonts themes`, or see them all with `./setup.sh --list`. Every step is safe to run again.

| To change | Edit |
|---|---|
| Debian packages | `setup/packages.txt` |
| Programs, fonts and themes from elsewhere | `setup/downloads.txt` |
| How things are set up | the matching `step_` function in `setup.sh` |

The main font, Comic Code, is paid and not included. Put its `.otf` files in `~/Downloads/Comic Code` before running, or run `./setup.sh fonts` later.
