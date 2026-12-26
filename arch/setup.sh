#!/usr/bin/env bash
#
# Sets up my sway desktop on a fresh Arch Linux (64-bit Intel).
#
#   ./setup.sh                 run every step, in order
#   ./setup.sh fonts themes    run only these steps
#   ./setup.sh --list          show the steps
#
# Run it as your normal user. It asks for your password when it needs sudo.
# Every step can be run again safely.
#
# What to install lives in two lists, so most changes don't touch this file:
#   packages.txt     programs from the Arch repos
#   downloads.txt    everything else, with versions and checksums
#
# The configs it links are in the folder above this one.

# Stop at the first error instead of carrying on with a half-done setup.
set -Eeuo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
DOTFILES=${DOTFILES:-$HOME/github/dotfiles}
BIN=$HOME/.local/bin
SHARE=$HOME/.local/share

NVM_VERSION=v0.42.0
NODE_VERSION=26.15.1

# The steps, in the order they run. Each one is a function named step_<name>.
STEPS=(packages aur dotfiles shell programs node fonts themes services boot)


# ---------------------------------------------------------------- helpers ---

say()  { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

# download NAME: fetch NAME from downloads.txt into $TMP and verify it.
download() {
  local name=$1 sum url
  [[ -e $TMP/$name ]] && return
  read -r sum url < <(awk -v n="$name" '$1 == n {print $2, $3}' "$HERE/downloads.txt") ||
    die "$name is not in downloads.txt"
  echo "downloading $name"
  curl -fsSL --retry 3 --connect-timeout 10 -o "$TMP/$name.part" "$url" || die "Could not download $url"
  echo "$sum  $TMP/$name.part" | sha256sum --check --quiet || die "$name does not match its checksum"
  mv "$TMP/$name.part" "$TMP/$name"
}

# clone URL FOLDER [VERSION]: get a git repo, unless FOLDER already exists.
# VERSION is a tag or commit. Without it you get the newest code.
clone() {
  local url=$1 folder=$2 version=${3:-HEAD}
  if [[ -e $folder ]]; then echo "already there: $folder"; return; fi
  echo "cloning $url"
  rm -rf "$folder.part"    # left over if an earlier run was interrupted
  git init -q "$folder.part"
  git -C "$folder.part" remote add origin "$url"
  git -C "$folder.part" fetch -q --depth 1 origin "$version"
  git -C "$folder.part" checkout -q FETCH_HEAD
  mv "$folder.part" "$folder"
}

# aur NAME: build and install a package from the AUR, unless it is installed.
# makepkg -s installs what the build needs, -r removes it again afterwards.
aur() {
  local name=$1
  if pacman -Qq "$name" &> /dev/null; then echo "already installed: $name"; return; fi
  clone "https://aur.archlinux.org/$name.git" "$TMP/aur-$name"
  (cd "$TMP/aur-$name" && makepkg -sir --noconfirm)
}

# set_line FILE START LINE: replace the line that begins with START by LINE,
# or add LINE at the end if there is none.
set_line() {
  local file=$1 start=$2 line=$3
  if sudo grep -q "^$start" "$file" 2> /dev/null; then
    sudo sed -i "s|^$start.*|$line|" "$file"
  else
    echo "$line" | sudo tee -a "$file" > /dev/null
  fi
}


# ------------------------------------------------------------------ steps ---

step_packages() {
  local packages
  mapfile -t packages < <(sed 's/#.*//' "$HERE/packages.txt" | xargs -n1)

  # Always update everything (-u) too: Arch breaks if you mix old and new packages.
  sudo pacman -Syu --needed --noconfirm "${packages[@]}"
}

# Not in the Arch repos. The AUR is run by users, not by Arch: to check a
# package first, read its PKGBUILD on https://aur.archlinux.org
step_aur() {
  # My lock screen config needs swaylock-effects (blur, clock).
  # It replaces the plain swaylock, so that has to go first.
  if pacman -Qq swaylock &> /dev/null; then sudo pacman -R --noconfirm swaylock; fi
  aur swaylock-effects

  aur waytrogen    # wallpaper picker, takes a few minutes to build

  # The sway config starts swaylock from ~/.local/bin.
  mkdir -p "$BIN"
  ln -sfn /usr/bin/swaylock "$BIN/swaylock"
}

# Links the configs into your home folder. Edit them in the dotfiles repo.
# Stow stops, without changing anything, if a real file is in the way.
step_dotfiles() {
  mkdir -p ~/.config ~/.local "$BIN" ~/Pictures/screenshots ~/github
  clone https://github.com/tejassharma-ts/dotfiles "$DOTFILES"
  [[ -d $DOTFILES/zsh ]] || die "$DOTFILES has no zsh folder, so it is an old version. Push the newest one and pull it here."

  cd "$DOTFILES"
  stow --no-folding --target ~/.config .config
  stow --no-folding --target ~/.local .local
  stow --no-folding --target ~ zsh

  clone https://github.com/tejassharma-ts/nvim ~/.config/nvim
}

step_shell() {
  local plugins=~/.oh-my-zsh/custom/plugins
  clone https://github.com/ohmyzsh/ohmyzsh ~/.oh-my-zsh
  clone https://github.com/zsh-users/zsh-autosuggestions "$plugins/zsh-autosuggestions"
  clone https://github.com/zsh-users/zsh-syntax-highlighting "$plugins/zsh-syntax-highlighting"
  sudo chsh -s /usr/bin/zsh "$USER"
}

step_programs() {
  mkdir -p "$BIN" ~/github

  # Ready to use: just copy them.
  local name
  for name in wlctl wl-color-picker; do
    download "$name"
    install -m 755 "$TMP/$name" "$BIN/"
  done

  # Clipboard history.
  download clipse.tar.gz
  mkdir -p "$TMP/clipse"
  tar -xzf "$TMP/clipse.tar.gz" -C "$TMP/clipse"
  install -m 755 "$(find "$TMP/clipse" -type f -name 'clipse*' -size +1M)" "$BIN/clipse"

  # YouTube Music. Its makers publish a ready-made Arch package.
  download ytm-rs.pkg.tar.zst
  sudo pacman -U --needed --noconfirm "$TMP/ytm-rs.pkg.tar.zst"

  # brillo: smooth brightness.
  clone https://gitlab.com/cameronnemo/brillo.git "$TMP/brillo" v1.4.13
  make -C "$TMP/brillo" CFLAGS=-O2
  install -m 755 "$TMP/brillo/build/brillo" "$BIN/"

  # Let the video group change the brightness, so brillo works without sudo.
  sudo tee /etc/udev/rules.d/90-backlight.rules > /dev/null << 'RULE'
ACTION=="add", SUBSYSTEM=="backlight", RUN+="/usr/bin/chgrp video /sys%p/brightness", RUN+="/usr/bin/chmod g+w /sys%p/brightness"
RULE
  sudo usermod -aG video "$USER"

  # sowon: timer.
  clone https://github.com/tsoding/sowon ~/github/sowon f33a70b762a8ac73ef6c32779a42c388e8a42fb5
  make -C ~/github/sowon sowon

  # Calculator: show the result while typing.
  local qalc=~/.config/qalculate/qalc.cfg
  if [[ ! -e $qalc ]]; then
    mkdir -p "$(dirname "$qalc")"
    printf '[Mode]\ncalculate_as_you_type=1\n' > "$qalc"
  fi
}

step_node() {
  clone https://github.com/nvm-sh/nvm ~/.nvm "$NVM_VERSION"

  # nvm isn't written for this script's strict settings, so give it its own bash.
  NVM_DIR=$HOME/.nvm bash -c '
    . "$NVM_DIR/nvm.sh" --no-use
    nvm install "$1" && nvm alias default "$1"
  ' bash "$NODE_VERSION"
}

# Most fonts are in packages.txt. These are the ones Arch doesn't have.
step_fonts() {
  local fonts=$SHARE/fonts
  mkdir -p "$fonts"/{ComicMono,NotoSymbols,Mine}

  download ComicMono.ttf
  download ComicMono-Bold.ttf
  install -m 644 "$TMP"/ComicMono*.ttf "$fonts/ComicMono/"

  # Symbols. The full package has hundreds of fonts, so take only these three.
  sudo pacman -Sw --noconfirm --cachedir "$TMP/noto" noto-fonts
  bsdtar -xf "$TMP"/noto/noto-fonts-[0-9]*.pkg.tar.zst -C "$fonts/NotoSymbols" --strip-components 4 \
    usr/share/fonts/noto/Noto{SansSymbols,SansSymbols2,SansMath}-Regular.ttf

  # Fonts you have to bring yourself: Comic Code (paid) and SF Pro (Apple).
  find "$HERE/fonts" -type f \( -iname '*.otf' -o -iname '*.ttf' \) -exec install -m 644 -t "$fonts/Mine" {} +

  fc-cache -f
  local name
  for name in 'Comic Code Ligatures' 'SF Pro'; do
    [[ -n $(fc-list "$name") ]] ||
      warn "$name is missing. Put its files in $HERE/fonts and run: ./setup.sh fonts"
  done
}

step_themes() {
  mkdir -p "$SHARE"/{themes,icons} ~/.config/Kvantum

  # GTK apps: Rosé Pine.
  download gtk-theme.tar.gz
  tar -xzf "$TMP/gtk-theme.tar.gz" -C "$TMP" --exclude='._*' --warning=no-unknown-keyword
  cp -r "$TMP/gtk3/rose-pine-gtk" "$SHARE/themes/"
  # Its "dark" files load a different theme's colours, so use the normal ones.
  local version
  for version in gtk-3.0 gtk-3.20; do
    cp "$SHARE/themes/rose-pine-gtk/$version"/{gtk.css,gtk-dark.css}
  done

  download gtk-icons.tar.gz
  tar -xzf "$TMP/gtk-icons.tar.gz" -C "$TMP" --exclude='._*' --warning=no-unknown-keyword
  cp -r "$TMP/icons/rose-pine-icons" "$SHARE/icons/"

  # Cursor: Qogir, black.
  clone https://github.com/vinceliuice/Qogir-icon-theme "$TMP/qogir" c633057ba0d27a504b3255144071c9691ed0264a
  mkdir -p "$SHARE/icons/Qogir-cursors"
  cp -r "$TMP/qogir/src/cursors/dist/." "$SHARE/icons/Qogir-cursors/"

  # Qt apps: Rosé Pine for Kvantum.
  clone https://github.com/rose-pine/kvantum "$TMP/kvantum" 816e3383d73f44c32423d6b43ce1dc66a528cefd
  tar -xzf "$TMP/kvantum/dist/rose-pine-iris.tar.gz" -C ~/.config/Kvantum --exclude='._*' --warning=no-unknown-keyword
  printf '[General]\ntheme=rose-pine-iris\n' > ~/.config/Kvantum/kvantum.kvconfig

  # On Wayland, GTK apps read these instead of gtk-3.0/settings.ini.
  local ui=org.gnome.desktop.interface font='SF Pro 11' mono='Comic Code Ligatures Medium 11'
  gsettings set $ui gtk-theme rose-pine-gtk
  gsettings set $ui icon-theme rose-pine-icons
  gsettings set $ui color-scheme prefer-dark
  gsettings set $ui cursor-theme Qogir-cursors
  gsettings set $ui cursor-size 19
  gsettings set $ui font-name "$font"
  gsettings set $ui document-font-name "$font"
  gsettings set $ui monospace-font-name "$mono"
}

# Debian starts services when you install them. Arch leaves that to you.
step_services() {
  sudo systemctl enable --now bluetooth.service power-profiles-daemon.service
  sudo systemctl enable --now fstrim.timer    # weekly SSD cleanup

  # The bar and the Wi-Fi menu only work with NetworkManager. Don't switch to it
  # here: that could cut the connection in the middle of the setup.
  systemctl is-enabled --quiet NetworkManager.service ||
    warn "NetworkManager is off. Turn off what you use now (iwd, systemd-networkd or dhcpcd) with
    'sudo systemctl disable --now NAME', then run 'sudo systemctl enable --now NetworkManager' and 'nmtui'."

  # My own: low battery warning, and a sound when the charger is plugged in.
  systemctl --user daemon-reload
  systemctl --user enable --now battery-low-notify.timer charger-arigato.service
}

step_boot() {
  # Skip the boot menu. Arch lets you pick a boot loader, so handle the common two.
  if sudo test -e /boot/loader/loader.conf; then
    # systemd-boot. Hold Space while starting to see the menu.
    set_line /boot/loader/loader.conf 'timeout' 'timeout 0'
  elif [[ -e /etc/default/grub ]] && sudo test -d /boot/grub; then
    # GRUB. Hold Esc while starting to see the menu.
    set_line /etc/default/grub 'GRUB_TIMEOUT_STYLE=' 'GRUB_TIMEOUT_STYLE=hidden'
    set_line /etc/default/grub 'GRUB_TIMEOUT=' 'GRUB_TIMEOUT=1'
    sudo grub-mkconfig -o /boot/grub/grub.cfg
  else
    warn "No systemd-boot or GRUB found in /boot, so the boot menu stays as it is."
  fi

  # Bigger text on the console, for a high-resolution screen.
  set_line /etc/vconsole.conf 'FONT=' 'FONT=ter-132b'
}


# ------------------------------------------------------------------- main ---

check_system() {
  [[ $EUID != 0 ]] || die "Run this as your normal user, not with sudo."
  command -v pacman > /dev/null || die "This needs Arch Linux."
  [[ $(uname -m) == x86_64 ]] || die "This needs a 64-bit Intel/AMD computer."
  command -v sudo > /dev/null ||
    die "sudo is missing. As root: pacman -S sudo, then allow the wheel group with visudo."
}

print_next_steps() {
  say "Done. Left to do by hand:"
  cat << END
  1. Reboot, log in on the console and run: sway
  2. Put your wallpapers in ~/walls (your walls repo is private, so set up your
     GitHub SSH key first) and pick one with Super+Shift+W
  3. Git: set your name and email, and your accounts in
     ~/.config/zsh/git-accounts.local.zsh (see .config/zsh/git-account.zsh)
END
}

main() {
  local step
  if [[ ${1:-} == --list ]]; then printf '%s\n' "${STEPS[@]}"; exit; fi

  # Check every name first, so a typo doesn't stop it halfway.
  for step in "$@"; do
    [[ " ${STEPS[*]} " == *" $step "* ]] || die "Unknown step '$step'. Steps: ${STEPS[*]}"
  done
  check_system

  # Downloads and builds go here. Deleted at the end, also after an error.
  TMP=$(mktemp -d)
  chmod 755 "$TMP"    # pacman downloads as another user, who must get in here
  trap 'sudo rm -rf "$TMP"' EXIT
  trap 'warn "Stopped in step: ${step:-?}. Fix the problem, then run that step again."' ERR

  # No steps named: do them all.
  local todo=("$@")
  [[ $# -gt 0 ]] || todo=("${STEPS[@]}")
  for step in "${todo[@]}"; do
    say "$step"
    cd "$HOME"
    "step_$step"
  done

  [[ $# -gt 0 ]] || print_next_steps
}

main "$@"
