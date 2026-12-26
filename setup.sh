#!/usr/bin/env bash
#
# Sets up my sway desktop on Debian 13 (64-bit Intel/AMD).
#
#   ./setup.sh                 run every step, in order
#   ./setup.sh fonts themes    run only these steps
#   ./setup.sh --list          show the steps
#
# Run it as your normal user. It asks for your password when it needs sudo.
# Every step can be run again safely.
#
# What to install lives in two lists, so most changes don't touch this file:
#   setup/packages.txt     Debian packages
#   setup/downloads.txt    everything else, with versions and checksums

set -Eeuo pipefail

DOTFILES=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BIN=$HOME/.local/bin
SHARE=$HOME/.local/share

NVIM_VERSION=0.13.0     # keep in step with nvim.tar.gz in downloads.txt
NVM_VERSION=v0.42.0
NODE_VERSION=26.15.1

# Comic Code is a paid font, so it can't be in this public repo.
# Put your copy here, or run:  COMIC_CODE_DIR=/some/folder ./setup.sh fonts
COMIC_CODE_DIR=${COMIC_CODE_DIR:-$HOME/Downloads/Comic Code}

# The steps, in the order they run. Each one is a function named step_<name>.
STEPS=(packages dotfiles shell programs neovim node fonts themes services boot)


# ---------------------------------------------------------------- helpers ---

say()  { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

# download NAME: fetch NAME from downloads.txt into $TMP and verify it.
download() {
  local name=$1 sum url
  [[ -e $TMP/$name ]] && return
  read -r sum url < <(awk -v n="$name" '$1 == n {print $2, $3}' "$DOTFILES/setup/downloads.txt") ||
    die "$name is not in setup/downloads.txt"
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


# ------------------------------------------------------------------ steps ---

step_packages() {
  local packages
  mapfile -t packages < <(sed 's/#.*//' "$DOTFILES/setup/packages.txt" | xargs -n1)

  sudo apt-get update
  sudo apt-get install -y "${packages[@]}"

  # Newer than Debian 13 has, or not in Debian at all.
  download rofi.deb
  download waytrogen.deb
  download ytm-rs.deb
  sudo apt-get install -y "$TMP"/{rofi,waytrogen,ytm-rs}.deb

  # Lets you change the screen brightness without sudo.
  sudo usermod -aG video "$USER"
}

# Links the configs into your home folder. Edit them here, in the repo.
# Stow stops, without changing anything, if a real file is in the way.
step_dotfiles() {
  mkdir -p ~/.config ~/.local "$BIN" ~/Pictures/screenshots
  cd "$DOTFILES"
  stow --no-folding --target ~/.config .config
  stow --no-folding --target ~/.local .local
  stow --no-folding --target ~ zsh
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
  for name in bluetui wlctl wl-color-picker; do
    download "$name"
    install -m 755 "$TMP/$name" "$BIN/"
  done

  # Need unpacking first.
  download clipse.tar.gz
  mkdir -p "$TMP/clipse"
  tar -xzf "$TMP/clipse.tar.gz" -C "$TMP/clipse"
  install -m 755 "$(find "$TMP/clipse" -type f -name 'clipse*' -size +1M)" "$BIN/clipse"

  download yazi.zip
  unzip -qo "$TMP/yazi.zip" -d "$TMP/yazi"
  install -m 755 "$TMP"/yazi/*/{yazi,ya} "$BIN/"

  # Need building: brillo (smooth brightness) and sowon (timer).
  clone https://gitlab.com/cameronnemo/brillo.git "$TMP/brillo" v1.4.13
  make -C "$TMP/brillo" CFLAGS=-O2
  install -m 755 "$TMP/brillo/build/brillo" "$BIN/"

  clone https://github.com/tsoding/sowon ~/github/sowon f33a70b762a8ac73ef6c32779a42c388e8a42fb5
  make -C ~/github/sowon sowon

  # Calculator: show the result while typing.
  local qalc=~/.config/qalculate/qalc.cfg
  if [[ ! -e $qalc ]]; then
    mkdir -p "$(dirname "$qalc")"
    printf '[Mode]\ncalculate_as_you_type=1\n' > "$qalc"
  fi
}

step_neovim() {
  local folder=~/.local/opt/nvim-$NVIM_VERSION
  mkdir -p ~/.local/opt ~/.config "$BIN"

  if [[ ! -e $folder ]]; then
    download nvim.tar.gz
    tar -xzf "$TMP/nvim.tar.gz" -C "$TMP"
    mv "$TMP/nvim-linux-x86_64" "$folder"
  fi
  ln -sfn "$folder/bin/nvim" "$BIN/nvim"

  # nvim uses tree-sitter for syntax highlighting.
  download tree-sitter.gz
  gunzip -c "$TMP/tree-sitter.gz" > "$TMP/tree-sitter"
  install -m 755 "$TMP/tree-sitter" "$BIN/"

  clone https://github.com/tejassharma-ts/nvim ~/.config/nvim
}

step_node() {
  clone https://github.com/nvm-sh/nvm ~/.nvm "$NVM_VERSION"

  # nvm isn't written for this script's strict settings, so give it its own bash.
  NVM_DIR=$HOME/.nvm bash -c '
    . "$NVM_DIR/nvm.sh" --no-use
    nvm install "$1" && nvm alias default "$1"
  ' bash "$NODE_VERSION"
}

step_fonts() {
  local fonts=$SHARE/fonts
  mkdir -p "$fonts"/{ComicMono,JetBrainsMonoNerd,FontAwesome,NotoSymbols}

  download ComicMono.ttf
  download ComicMono-Bold.ttf
  install -m 644 "$TMP"/ComicMono*.ttf "$fonts/ComicMono/"

  download jetbrains.tar.xz
  mkdir -p "$TMP/jetbrains"
  tar -xJf "$TMP/jetbrains.tar.xz" -C "$TMP/jetbrains"
  install -m 644 "$TMP"/jetbrains/JetBrainsMonoNerdFont-*.ttf "$fonts/JetBrainsMonoNerd/"

  # Icons in the bar.
  download fontawesome.zip
  unzip -qo "$TMP/fontawesome.zip" -d "$TMP/fontawesome"
  find "$TMP/fontawesome" -name '*.otf' -exec install -m 644 -t "$fonts/FontAwesome" {} +

  # Symbols. The full package has hundreds of fonts, so take only these three.
  (cd "$TMP" && apt-get download fonts-noto-core && dpkg-deb -x fonts-noto-core_*.deb noto)
  find "$TMP/noto" \( -name 'NotoSansSymbols-Regular.ttf' -o -name 'NotoSansSymbols2-Regular.ttf' \
    -o -name 'NotoSansMath-Regular.ttf' \) -exec install -m 644 -t "$fonts/NotoSymbols" {} +

  if compgen -G "$COMIC_CODE_DIR/*Ligatures*.otf" > /dev/null; then
    mkdir -p "$fonts/ComicCodeLigatures"
    install -m 644 "$COMIC_CODE_DIR"/*Ligatures*.otf "$fonts/ComicCodeLigatures/"
  elif [[ ! -e $fonts/ComicCodeLigatures ]]; then
    warn "Comic Code not found in: $COMIC_CODE_DIR"
    warn "Put the .otf files there and run: ./setup.sh fonts"
  fi

  fc-cache -f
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

step_services() {
  systemctl --user daemon-reload
  systemctl --user enable --now battery-low-notify.timer charger-arigato.service
}

step_boot() {
  # Skip the boot menu. Hold Esc while starting to see it.
  sudo mkdir -p /etc/default/grub.d
  printf 'GRUB_TIMEOUT_STYLE=hidden\nGRUB_TIMEOUT=1\n' |
    sudo tee /etc/default/grub.d/hide-menu.cfg > /dev/null
  sudo update-grub

  # Bigger text on the console, for a high-resolution screen.
  sudo sed -i 's/^FONTFACE=.*/FONTFACE="TerminusBold"/; s/^FONTSIZE=.*/FONTSIZE="16x32"/' \
    /etc/default/console-setup
  sudo setupcon --save-only
}


# ------------------------------------------------------------------- main ---

check_system() {
  [[ $EUID != 0 ]] || die "Run this as your normal user, not with sudo."
  [[ $(dpkg --print-architecture 2> /dev/null) == amd64 ]] || die "This needs Debian on a 64-bit Intel/AMD computer."
  command -v sudo > /dev/null ||
    die "sudo is missing. Run: su -c 'apt install sudo && /usr/sbin/usermod -aG sudo $USER', then log in again."
  local codename
  codename=$(. /etc/os-release && echo "${VERSION_CODENAME:-unknown}")
  [[ $codename == trixie ]] || warn "Written for Debian 13 (trixie). This is $codename, so some packages may differ."
}

print_next_steps() {
  say "Done. Left to do by hand:"
  cat << EOF
  1. Reboot, log in on the console and run: sway
  2. Put your wallpapers in ~/walls (your walls repo is private, so set up your
     GitHub SSH key first) and pick one with Super+Shift+W
  3. Git: set your name and email, and your accounts in
     ~/.config/zsh/git-accounts.local.zsh (see .config/zsh/git-account.zsh)
  4. If the bar shows no Wi-Fi although you're online, let NetworkManager take over:
     sudo bash $DOTFILES/setup/wifi-to-networkmanager.sh
EOF
}

main() {
  local step
  if [[ ${1:-} == --list ]]; then printf '%s\n' "${STEPS[@]}"; exit; fi

  # Check every name first, so a typo doesn't stop it halfway.
  for step in "$@"; do
    [[ " ${STEPS[*]} " == *" $step "* ]] || die "Unknown step '$step'. Steps: ${STEPS[*]}"
  done
  check_system

  TMP=$(mktemp -d)
  chmod 755 "$TMP"    # apt reads the downloaded packages as another user
  trap 'rm -rf "$TMP"' EXIT
  trap 'warn "Stopped in step: ${step:-?}. Fix the problem, then run that step again."' ERR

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
