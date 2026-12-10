#!/bin/bash

set -euo pipefail

# Ensure script runs from its own directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Color variables
BOLD="\e[1m"
RED="\e[31m"
GREEN="\e[32m"
YELLOW="\e[33m"
BLUE="\e[34m"
MAGENTA="\e[35m"
CYAN="\e[36m"
RESET="\e[0m"

center_box() {
  local msg1="$1"
  local msg2="$2"
  local msg3="$3"
  echo -e "${RED}${BOLD}#############################################"
  printf "#%*s%*s#\n" $(( (43 + ${#msg1}) / 2 )) "$msg1" $(( (43 - ${#msg1}) / 2 )) ""
  printf "#%*s%*s#\n" $(( (43 + ${#msg2}) / 2 )) "$msg2" $(( (43 - ${#msg2}) / 2 )) ""
  printf "#%*s%*s#\n" $(( (43 + ${#msg3}) / 2 )) "$msg3" $(( (43 - ${#msg3}) / 2 )) ""
  echo -e "#############################################${RESET}\n"
}

header() {
  local title="$1"
  local len=${#title}
  local pad=$(( (45 - len) / 2 ))
  [ "$pad" -lt 2 ] && pad=2
  local border
  border=$(printf '=%.0s' $(seq 1 "$pad"))
  echo -e "\n${CYAN}${BOLD}${border} $title ${border}${RESET}\n"
}

detect_distro() {
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
  else
    echo -e "${RED}Cannot read /etc/os-release.${RESET}"
    exit 1
  fi

  if command -v pacman >/dev/null 2>&1; then
    DISTRO="arch"
  elif command -v dnf >/dev/null 2>&1 && [[ "${ID:-}" == "fedora" || "${ID_LIKE:-}" == *"fedora"* ]]; then
    DISTRO="fedora"
  elif [[ "${ID:-}" == "debian" && "${VERSION_ID:-}" == "13" ]]; then
    DISTRO="debian"
  else
    echo -e "${RED}Unsupported distro (${PRETTY_NAME:-unknown}): need Arch, Fedora, or Debian 13 (trixie) KDE.${RESET}"
    exit 1
  fi
  echo "Detected distribution: $DISTRO (${PRETTY_NAME:-$DISTRO})"
}

clear
center_box "Be Careful" "This will override your Rice!!" "Proceed at your own risk!"

read -r -p "Are you sure you want to continue? (y/n): " confirm
if [[ ! $confirm =~ ^[Yy]$ ]]; then
  echo "Operation cancelled."
  exit 1
fi

detect_distro

if ! command -v sudo >/dev/null 2>&1; then
  echo -e "${RED}sudo is required. On Debian, run 'su -c \"apt install sudo && usermod -aG sudo $USER\"' and re-login first.${RESET}"
  exit 1
fi

#############################################
# Arch Linux package setup
#############################################

add_xerolinux_repo() {
  if grep -Pq '^\[xerolinux\]' /etc/pacman.conf; then
    echo "XeroLinux repo already present."
  else
    echo "Adding XeroLinux repository..."
    echo -e "\n[xerolinux]\nSigLevel = Optional TrustAll\nServer = https://repos.xerolinux.xyz/\$repo/\$arch" | sudo tee -a /etc/pacman.conf >/dev/null
  fi
}

add_chaotic_aur() {
  if ! grep -q "\[chaotic-aur\]" /etc/pacman.conf; then
    header "Adding The Chaotic-AUR Repository"
    sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
    sudo pacman-key --lsign-key 3056513887B78AEB
    sudo pacman -U --noconfirm 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst'
    sudo pacman -U --noconfirm 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst'
    echo -e '\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist' | sudo tee -a /etc/pacman.conf
    echo "Chaotic-AUR Repository added!"
  else
    echo "Chaotic-AUR Repository already added."
  fi
}

setup_aur_helper() {
  if command -v paru >/dev/null 2>&1; then
    AUR_HELPER="paru"
  elif command -v yay >/dev/null 2>&1; then
    AUR_HELPER="yay"
  else
    header "AUR Helper Setup"
    echo "Choose AUR helper to install:"
    select choice in "paru" "yay"; do
      case "$choice" in
        paru|yay)
          sudo pacman -Syy "$choice"
          AUR_HELPER="$choice"
          break
          ;;
        *)
          echo "Invalid choice."
          ;;
      esac
    done
  fi
  echo "Using AUR helper: $AUR_HELPER"
}

install_arch_packages() {
  header "Adding Repositories"
  add_xerolinux_repo
  add_chaotic_aur

  header "Installing Native Packages"
  sudo pacman -Sy --noconfirm --needed \
    cava kwin-zones btop imagemagick kvantum unzip jq xmlstarlet fastfetch \
    ttf-hack-nerd ttf-fira-code kdeconnect ttf-terminus-nerd python-websockets \
    noto-fonts-emoji ttf-meslo-nerd qt6-websockets adw-gtk-theme

  setup_aur_helper

  header "Installing AUR Packages"
  $AUR_HELPER -S --noconfirm --needed \
    ttf-meslo-nerd-font-powerlevel10k oh-my-posh-bin pacseek
}

#############################################
# Shared source/binary helpers (Fedora & Debian)
#############################################

install_nerd_fonts() {
  header "Installing Nerd Fonts"
  local version="v3.2.1"
  local font_dir="$HOME/.local/share/fonts"
  local fonts=(Hack FiraCode Terminus Meslo)
  mkdir -p "$font_dir"

  for font in "${fonts[@]}"; do
    if find "$font_dir" -iname "*${font}*Nerd*" -print -quit 2>/dev/null | grep -q .; then
      echo "$font Nerd Font already present."
      continue
    fi
    echo "Downloading $font Nerd Font..."
    if curl -fL "https://github.com/ryanoasis/nerd-fonts/releases/download/${version}/${font}.zip" \
        -o "/tmp/${font}.zip"; then
      mkdir -p "$font_dir/${font}-NF"
      unzip -oq "/tmp/${font}.zip" -d "$font_dir/${font}-NF"
      rm -f "/tmp/${font}.zip"
    else
      echo "Warning: failed to download $font, skipping."
    fi
  done
  fc-cache -f >/dev/null 2>&1 || true
}

install_kurve_cava_plugin() {
  header "Building Kurve CAVA Visualizer Plugin"
  local work_dir
  work_dir=$(mktemp -d)
  if git clone --depth=1 --branch v3.5.1 https://github.com/luisbocanegra/kurve.git "$work_dir/kurve" \
     || git clone --depth=1 https://github.com/luisbocanegra/kurve.git "$work_dir/kurve"; then
    ( cd "$work_dir/kurve" && bash ./install.sh ) \
      || echo "Warning: Kurve plugin build failed; widget will use QtWebSockets fallback."
  else
    echo "Warning: failed to clone Kurve; widget will use QtWebSockets fallback."
  fi
  rm -rf "$work_dir"
}

install_oh_my_posh() {
  if command -v oh-my-posh >/dev/null 2>&1; then
    echo "oh-my-posh already present."
    return
  fi
  header "Installing Oh-My-Posh"
  local installer
  installer=$(mktemp)
  if ! curl -fsSL https://ohmyposh.dev/install.sh -o "$installer"; then
    rm -f "$installer"
    echo "Warning: Failed to download Oh-My-Posh installer."
    return 0
  fi
  sudo mkdir -p /usr/local/bin
  sudo bash "$installer" -d /usr/local/bin || echo "Warning: Oh-My-Posh install failed."
  rm -f "$installer"
}

#############################################
# Fedora package setup
#############################################

install_dnfseek() {
  header "Installing dnfseek (pacseek replacement)"
  if command -v dnfseek >/dev/null 2>&1; then
    echo "dnfseek already present."
    return
  fi
  local work_dir
  work_dir=$(mktemp -d)
  if git clone --depth=1 https://github.com/OmarHesham2356/dnfseek.git "$work_dir/dnfseek"; then
    sudo install -m755 "$work_dir/dnfseek/dnfseek.sh" /usr/local/bin/dnfseek
  else
    echo "Warning: failed to clone dnfseek, skipping."
  fi
  rm -rf "$work_dir"
}

install_fedora_packages() {
  header "Installing Fedora Packages"
  sudo dnf install -y \
    git curl unzip fzf jq xmlstarlet ImageMagick fastfetch btop cava python3 \
    kvantum kde-connect python3-websockets qt6-qtwebsockets-devel \
    fira-code-fonts google-noto-emoji-fonts adw-gtk3-theme fontconfig \
    gcc-c++ cmake extra-cmake-modules libplasma-devel

  install_kurve_cava_plugin
  install_nerd_fonts
  install_oh_my_posh
  install_dnfseek
}

#############################################
# Debian 13 (trixie) package setup
#############################################

install_adw_gtk3() {
  header "Installing adw-gtk3 Theme"
  local theme_dir="$HOME/.local/share/themes"
  if [ -d "$theme_dir/adw-gtk3" ] || [ -d /usr/share/themes/adw-gtk3 ]; then
    echo "adw-gtk3 already present."
    return
  fi
  local version="v6.5"
  local sha256="a81780fadfc432be0fc3d89c4ebb41aa28e4f032d42c36f9789c57dd10cfa41c"
  local work_dir
  work_dir=$(mktemp -d)
  local archive="$work_dir/adw-gtk3.tar.xz"
  if ! curl -fL "https://github.com/lassekongo83/adw-gtk3/releases/download/${version}/adw-gtk3${version}.tar.xz" \
      -o "$archive"; then
    echo "Warning: failed to download adw-gtk3, skipping."
    rm -rf "$work_dir"
    return
  fi
  if ! echo "${sha256}  ${archive}" | sha256sum -c --quiet -; then
    echo "Warning: adw-gtk3 checksum mismatch, skipping."
    rm -rf "$work_dir"
    return
  fi
  mkdir -p "$work_dir/extract" "$theme_dir"
  if tar -xJf "$archive" -C "$work_dir/extract"; then
    find "$work_dir/extract" -mindepth 1 -maxdepth 2 -type d -name 'adw-gtk3*' \
      -exec cp -rf {} "$theme_dir/" \;
    [ -d "$theme_dir/adw-gtk3" ] || echo "Warning: adw-gtk3 not found in archive."
  else
    echo "Warning: failed to extract adw-gtk3, skipping."
  fi
  rm -rf "$work_dir"
}

install_debian_packages() {
  header "Installing Debian 13 (trixie) Packages"
  sudo apt-get update
  sudo apt-get install -y \
    git curl unzip xz-utils fzf jq xmlstarlet imagemagick fastfetch btop cava \
    python3 python3-websockets python3-dbus python3-gi gir1.2-glib-2.0 \
    qt-style-kvantum qt-style-kvantum-themes kdeconnect \
    fonts-firacode fonts-noto-color-emoji fontconfig \
    cmake extra-cmake-modules g++ \
    qt6-base-dev qt6-declarative-dev qt6-websockets-dev \
    qml6-module-qtwebsockets qml6-module-qt5compat-graphicaleffects \
    libplasma-dev libkf6config-dev libkf6coreaddons-dev libkf6i18n-dev libkf6package-dev \
    sddm-theme-breeze libnotify-bin

  install_adw_gtk3
  install_kurve_cava_plugin
  install_nerd_fonts
  install_oh_my_posh
}

#############################################
# Shared theme & wallpaper steps
#############################################

install_tela_icons() {
  header "Installing Tela-circle Icon Theme"
  if [ -d "$HOME/.local/share/icons/Tela-circle-purple-dark" ] \
     || [ -d /usr/share/icons/Tela-circle-purple-dark ]; then
    echo "Tela-circle already present."
    return
  fi
  local work_dir
  work_dir=$(mktemp -d)
  if git clone --depth=1 https://github.com/vinceliuice/Tela-circle-icon-theme.git "$work_dir/Tela-circle"; then
    ( cd "$work_dir/Tela-circle" && bash ./install.sh -c purple ) || echo "Warning: Tela-circle install failed."
  else
    echo "Warning: failed to clone Tela-circle, skipping."
  fi
  rm -rf "$work_dir"
}

install_xero_wallpapers() {
  header "Installing XeroLinux KDE Wallpapers"
  local work_dir
  work_dir=$(mktemp -d)
  if git clone --depth=1 https://github.com/xerolinux/kde-wallpapers.git "$work_dir/kde-wallpapers"; then
    sudo cp -rf "$work_dir/kde-wallpapers/usr/." /usr/
  else
    echo "Warning: failed to clone kde-wallpapers, skipping."
  fi
  rm -rf "$work_dir"
}

#############################################
# Distro-specific config adaptation
#############################################

strip_arch_plasmoids() {
  local home="$1"
  rm -rf "$home/.local/share/plasma/plasmoids/com.github.exequtic.apdatifier" \
         "$home/.config/apdatifier" \
         "$home/.config/pacseek" \
         "$home/.local/share/baloo/index-lock"
}

clean_plasma_applets_and_kwin() {
  local home="$1"
  local icon_replacement="$2"
  local applet_config="$home/.config/plasma-org.kde.plasma.desktop-appletsrc"
  local lnf_layout="$home/.local/share/plasma/look-and-feel/XeroLayan/contents/layouts/org.kde.plasma.desktop-layout.js"
  local kwin_config="$home/.config/kwinrc"
  local fallback_wall="/usr/share/wallpapers/Xero-Plasma21.jpg"
  [ -f "$fallback_wall" ] || fallback_wall="/usr/share/wallpapers/Next/contents/images/1920x1080.png"

  if [ -f "$applet_config" ]; then
    python3 - "$applet_config" "$home" "$icon_replacement" "$fallback_wall" <<'PY'
import re, sys

path, home, icon_name, wall = sys.argv[1:5]
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

# 1. Replace hardcoded /home/techxero paths with target user's $HOME
text = text.replace("/home/techxero", home)

# 2. Replace Arch logo with distro/KDE start icon
text = text.replace("distributor-logo-archlinux", icon_name)

# 3. Point missing techxero wallpapers to installed system wallpaper
text = re.sub(
    r"^Image=file://.*/Pictures/wallpapers/.*$",
    f"Image=file://{wall}",
    text,
    flags=re.M,
)

# 4. Strip apdatifier from system tray lists
text = re.sub(r",?com\.github\.exequtic\.apdatifier", "", text)

# 5. Remove dead XeroLinux Toolkit icon applet & widget reference
text = re.sub(
    r'\{"id":233,"name":"org\.kde\.plasma\.icon","title":"XeroLinux Toolkit"[^}]*\},?',
    "",
    text,
)
text = text.replace("url=file:///usr/share/applications/xero-toolkit.desktop\n", "")

with open(path, "w", encoding="utf-8") as f:
    f.write(text)
PY
  fi

  if [ -f "$lnf_layout" ]; then
    sed -i \
      -e "s#/home/techxero#$home#g" \
      -e "s#distributor-logo-archlinux#$icon_replacement#g" \
      "$lnf_layout"
  fi

  if [ -f "$kwin_config" ]; then
    sed -i \
      -e 's/^kwin4_effect_maximize_xrenderEnabled=true$/kwin4_effect_maximize_xrenderEnabled=false/' \
      -e '/^Meta=org\.kde\.lattedock/d' \
      "$kwin_config"
  fi
}

adapt_fastfetch_for_fedora() {
  local config="$1/.config/fastfetch/config.jsonc"
  [ -f "$config" ] || return 0
  sed -i \
    -e 's#"source": "~/.config/fastfetch/ArchP.png",#"source": "fedora",#' \
    -e 's#"type": "kitty",#"type": "builtin",#' \
    -e 's#"width": 30,#"width": 13,#' \
    -e 's#"top": 8,#"top": 6,#' \
    "$config"
  python3 - "$config" <<'PY'
import re, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as file:
    config = file.read()
pattern = re.compile(r'"type": "kernel",(\s*\n\s*"key": "[^"]*",\s*\n\s*"keyColor": "yellow")')
replacement = (
    '"type": "command",\\1,\n'
    '            "text": "echo Linux $(uname -r | sed \'s/\\\\.fc[0-9]*\\\\..*//\')"'
)
config = pattern.sub(replacement, config, count=1)
with open(path, "w", encoding="utf-8") as file:
    file.write(config)
PY
}

adapt_configs_for_debian() {
  local home="$1"
  strip_arch_plasmoids "$home"
  local fastfetch_config="$home/.config/fastfetch/config.jsonc"
  if [ -f "$fastfetch_config" ]; then
    sed -i \
      -e 's#"source": "~/.config/fastfetch/ArchP.png",#"source": "debian",#' \
      -e 's#"type": "kitty",#"type": "builtin",#' \
      -e 's#"width": 30,#"width": 13,#' \
      -e 's#"top": 8,#"top": 6,#' \
      "$fastfetch_config"
  fi
  clean_plasma_applets_and_kwin "$home" "start-here-kde"
  local konsole_profile="$home/.local/share/konsole/XeroLinux.profile"
  [ ! -f "$konsole_profile" ] || \
    sed -i 's/^TerminalColumns=105$/TerminalColumns=120/' "$konsole_profile"
}

adapt_configs_for_fedora() {
  local home="$1"
  strip_arch_plasmoids "$home"
  adapt_fastfetch_for_fedora "$home"
  clean_plasma_applets_and_kwin "$home" "goa-account-fedora"
  local konsole_profile="$home/.local/share/konsole/XeroLinux.profile"
  [ ! -f "$konsole_profile" ] || \
    sed -i 's/^TerminalColumns=105$/TerminalColumns=120/' "$konsole_profile"
}

#############################################
# Run package setup for detected distro
#############################################
if [ "$DISTRO" = "arch" ]; then
  install_arch_packages
elif [ "$DISTRO" = "fedora" ]; then
  install_fedora_packages
else
  install_debian_packages
fi

install_tela_icons
install_xero_wallpapers

header "Backing Up & Applying Rice"
backup_dir="$HOME/.config-backup-$(date +%Y.%m.%d-%H.%M.%S)"
echo "Backing up current config to $backup_dir"
[ -d "$HOME/.config" ] && cp -Rf "$HOME/.config" "$backup_dir"
cp -Rf Configs/Home/. "$HOME/"
sudo cp -Rf Configs/System/. /
sudo cp -Rf Configs/Home/. /root/

# Fix SDDM XeroDark background path (points to missing /usr/share/LayanWall/XeroLayanWallpaper.png)
if [ -f /usr/share/sddm/themes/XeroDark/theme.conf ]; then
  sudo sed -i 's|^background=.*|background=/usr/share/sddm/themes/XeroDark/bg.png|' \
    /usr/share/sddm/themes/XeroDark/theme.conf
fi

if [ "$DISTRO" = "fedora" ]; then
  header "Adapting Configs For Fedora"
  adapt_configs_for_fedora "$HOME"
  sudo bash -c "$(declare -f adapt_configs_for_fedora strip_arch_plasmoids adapt_fastfetch_for_fedora clean_plasma_applets_and_kwin); adapt_configs_for_fedora /root"
elif [ "$DISTRO" = "debian" ]; then
  header "Adapting Configs For Debian 13"
  adapt_configs_for_debian "$HOME"
  sudo bash -c "$(declare -f adapt_configs_for_debian strip_arch_plasmoids clean_plasma_applets_and_kwin); adapt_configs_for_debian /root"
fi

header "Setting up Fastfetch"
read -r -p "Enable fastfetch on terminal launch? (y/n): " response
if [[ $response =~ ^[Yy]$ ]]; then
  shell_rc="$HOME/.${SHELL##*/}rc"
  touch "$shell_rc"
  if ! grep -Fxq 'fastfetch' "$shell_rc"; then
    echo -e "\nfastfetch" >> "$shell_rc"
    echo "fastfetch added to $shell_rc"
  else
    echo "fastfetch already present in $shell_rc"
  fi
else
  echo "Skipped fastfetch setup."
fi

header "Injecting Oh-My-Posh into Shell"
bashrc_file="$HOME/.bashrc"
touch "$bashrc_file"
grep -qxF '# Oh-My-Posh Config' "$bashrc_file" || echo -e '\n# Oh-My-Posh Config' >> "$bashrc_file"
grep -qxF 'eval "$(oh-my-posh init bash --config $HOME/.config/ohmyposh/xero.omp.json)"' "$bashrc_file" || \
  echo 'eval "$(oh-my-posh init bash --config $HOME/.config/ohmyposh/xero.omp.json)"' >> "$bashrc_file"
echo "Oh-My-Posh injection complete."

set_grub_option() {
  local key="$1" val="$2"
  if grep -q "^${key}=" /etc/default/grub; then
    sudo sed -i "s|^${key}=.*|${key}=${val}|" /etc/default/grub
  elif grep -q "^#${key}=" /etc/default/grub; then
    sudo sed -i "s|^#${key}=.*|${key}=${val}|" /etc/default/grub
  else
    echo "${key}=${val}" | sudo tee -a /etc/default/grub >/dev/null
  fi
}

header "Installing GRUB Theme"
if [ -d "/boot/grub" ] || [ -d "/boot/grub2" ]; then
  set_grub_option GRUB_GFXMODE 1920x1080x32
  if [ "$DISTRO" = "fedora" ] || [ "$DISTRO" = "debian" ]; then
    set_grub_option GRUB_TIMEOUT 5
    set_grub_option GRUB_TIMEOUT_STYLE menu
  fi
  sudo bash ./Grub.sh
else
  echo "GRUB not detected, skipping theme."
fi

header "Installing Layan KDE Theme"
layan_dir=$(mktemp -d)
if git clone --depth=1 https://github.com/vinceliuice/Layan-kde.git "$layan_dir/Layan-kde"; then
  ( cd "$layan_dir/Layan-kde" && bash install.sh ) || echo "Warning: Layan-kde install failed."
else
  echo "Warning: Failed to clone Layan-kde"
fi
rm -rf "$layan_dir"

center_box "All Done" "Setup Complete!" "Please reboot to apply settings."
