#!/bin/sh
# Set up a Mac to feel like the Arch/xmonad machine.
# Safe to re-run: existing files are moved aside, correct links are left alone.
#
#   git clone git@github.com:Nameer6g6/dotfiles.git ~/dotfiles
#   ~/dotfiles/macos/bootstrap.sh
set -eu

[ "$(uname)" = Darwin ] || { echo "This script is for macOS." >&2; exit 1; }

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

step() { printf '\n==> %s\n' "$*"; }

link() {
  src=$1 dest=$2
  if [ -L "$dest" ] && [ "$(readlink -- "$dest")" = "$src" ]; then
    printf 'ok: %s\n' "$dest"
    return
  fi
  mkdir -p -- "$(dirname -- "$dest")"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    backup=$dest.backup.$(date +%Y%m%d%H%M%S)
    printf 'backup: %s -> %s\n' "$dest" "$backup"
    mv -- "$dest" "$backup"
  fi
  printf 'link: %s -> %s\n' "$dest" "$src"
  ln -s -- "$src" "$dest"
}

# Link every git-tracked file under a repo path one by one, never the
# directory, so app data written next to them stays out of the public repo.
# An old directory link from earlier runs is turned into a real directory
# first (untracked files in it move out of the repo with it).
link_tracked() {
  path=$1
  if [ -L "$HOME/$path" ] && [ "$(readlink -- "$HOME/$path")" = "$repo/$path" ] &&
    [ -d "$repo/$path" ]; then
    printf 'unfold: %s\n' "$HOME/$path"
    rm -- "$HOME/$path"
    mv -- "$repo/$path" "$HOME/$path"
    git -C "$repo" ls-files -- "$path" | while IFS= read -r f; do
      mkdir -p -- "$(dirname -- "$repo/$f")"
      mv -- "$HOME/$f" "$repo/$f"
    done
  fi
  git -C "$repo" ls-files -- "$path" | while IFS= read -r f; do
    link "$repo/$f" "$HOME/$f"
  done
}

step "Homebrew"
if ! command -v brew >/dev/null 2>&1; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
# Homebrew ignores third-party taps until trusted; trust only what we use
for tap in felixkratz/formulae nikitabobko/tap; do
  brew tap "$tap"
done
if brew help trust >/dev/null 2>&1; then
  brew trust --formula felixkratz/formulae/borders
  brew trust --cask nikitabobko/tap/aerospace
fi
# coreutils ships its own `gfold` and refuses to install while the gfold
# git tool is linked (the Brewfile keeps it unlinked; aliasrc aliases it)
if brew list --formula gfold >/dev/null 2>&1; then
  brew unlink gfold >/dev/null
fi
brew bundle --file="$repo/macos/Brewfile"

step "Nix and the dotfiles flake"
# CLI and dev tools (nvim, tmux, git, language servers...) come from
# nix/flake.nix, the same list as on Arch
nix_sh=/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
if [ ! -r "$nix_sh" ]; then
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/install-nix" https://nixos.org/nix/install
  # Plain macOS PATH: the installer breaks on Homebrew's GNU chown
  env PATH=/usr/bin:/bin:/usr/sbin:/sbin sh "$tmp/install-nix" --daemon
  rm -rf "$tmp"
fi
# shellcheck disable=SC1090
. "$nix_sh"
nix_flags="--extra-experimental-features nix-command --extra-experimental-features flakes"
nix_list=$(nix $nix_flags profile list --json 2>/dev/null)
case $nix_list in
*'"dotfiles":'*) nix $nix_flags profile upgrade dotfiles ;;
*)
  # Older setups named the entry "nix", after the flake's directory
  case $nix_list in *'"nix":'*) nix $nix_flags profile remove nix ;; esac
  nix $nix_flags profile add "path:$repo/nix#dotfiles"
  ;;
esac
unset nix_sh nix_flags nix_list

step "Alacritty"
# Homebrew disabled the cask (not notarized), so install the release DMG
alacritty_version=0.17.0
if [ ! -d /Applications/Alacritty.app ]; then
  tmp=$(mktemp -d)
  curl -fL -o "$tmp/Alacritty.dmg" \
    "https://github.com/alacritty/alacritty/releases/download/v$alacritty_version/Alacritty-v$alacritty_version.dmg"
  mnt=$(hdiutil attach -nobrowse -readonly "$tmp/Alacritty.dmg" | awk -F'\t' '/\/Volumes\//{print $NF}')
  cp -R "$mnt/Alacritty.app" /Applications/
  hdiutil detach -quiet "$mnt"
  rm -rf "$tmp"
  # Unsigned app: let it open without the Gatekeeper prompt
  xattr -dr com.apple.quarantine /Applications/Alacritty.app 2>/dev/null || true
fi

step "Linking dotfiles"
for f in .zprofile .zshenv .tmux.conf .inputrc .ghci .haskeline; do
  link "$repo/$f" "$HOME/$f"
done
# Only what is useful on macOS; .local/share is deliberately not linked so
# work-laptop app data doesn't end up in the dotfiles repo.
for f in zsh aliasrc nvim alacritty wezterm lf git nix ctags flake8 pyradio sqruff gfold.toml stylua.toml; do
  [ -e "$repo/.config/$f" ] && link_tracked ".config/$f"
done
link_tracked .local/bin
link "$repo/macos/aerospace.toml" "$HOME/.config/aerospace/aerospace.toml"
link "$repo/macos/bordersrc" "$HOME/.config/borders/bordersrc"
# Link the directory, not karabiner.json: Karabiner rewrites the file in place
link "$repo/macos/karabiner" "$HOME/.config/karabiner"
mkdir -p "$HOME/.cache/zsh"

step "tmux plugin manager"
[ -d "$HOME/.tmux/plugins/tpm" ] ||
  git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"

step "macOS defaults"
# Fast key repeat for vim; holding a key repeats instead of showing the accent
# popup (Option dead keys still give ü/é/ñ)
defaults write -g KeyRepeat -int 2
defaults write -g InitialKeyRepeat -int 15
defaults write -g ApplePressAndHoldEnabled -bool false
# Top row sends F1–F12; Fn+key gives brightness/volume
defaults write -g com.apple.keyboard.fnState -bool true
# Ctrl+Cmd+drag anywhere in a window moves it, like xmonad's mod+drag
defaults write -g NSWindowShouldDragOnGesture -bool true
defaults write com.apple.dock autohide -bool true
# AeroSpace runs its own workspaces on a single macOS Space: one Space
# across all monitors (its recommended setup, needs a log out), never
# reordered, and Mission Control groups windows by app so they stay readable
defaults write com.apple.spaces spans-displays -bool true
defaults write com.apple.dock mru-spaces -bool false
defaults write com.apple.dock expose-group-apps -bool true
# Typing like Linux: no autocorrect, auto-capitals, smart quotes/dashes,
# double-space period or inline predictions
for key in NSAutomaticSpellingCorrectionEnabled NSAutomaticCapitalizationEnabled \
  NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled \
  NSAutomaticPeriodSubstitutionEnabled NSAutomaticInlinePredictionEnabled; do
  defaults write -g "$key" -bool false
done
# AeroSpace does the tiling: no macOS edge-drag tiling, no "click wallpaper to
# show desktop", no Quick Note hot corner, quick Mission Control
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
defaults write com.apple.dock wvous-br-corner -int 1
defaults write com.apple.dock expose-animation-duration -float 0.1
defaults write -g NSAutomaticWindowAnimationsEnabled -bool false
# Finder: hidden files, full paths, no .DS_Store on network drives
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder ShowPathbar -bool true
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
# Don't launch Music on the Play key or when headphones connect
launchctl disable "gui/$(id -u)/com.apple.rcd"
killall Dock Finder 2>/dev/null || true

step "Default browser"
# macOS asks to confirm: click Use "Chrome"
[ -d "/Applications/Google Chrome.app" ] && defaultbrowser chrome
# AltTab on Alt+` for all windows; AeroSpace keeps Alt+Tab to the current
# workspace (Karabiner sends Alt as Option). Its second shortcut is off.
defaults write com.lwouis.alt-tab-macos holdShortcut -string "⌥"
defaults write com.lwouis.alt-tab-macos nextWindowShortcut -string "\`"
defaults write com.lwouis.alt-tab-macos nextWindowShortcut2 -string ""

step "Workspace keys"
# AeroSpace owns Super+1..9, so macOS's "Switch to Desktop 1-9" (symbolic
# hotkeys 118-126) stays off
for n in 118 119 120 121 122 123 124 125 126; do
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add $n \
    '<dict><key>enabled</key><false/></dict>'
done
# Alt+0 switches input source (hotkey 60) instead of Ctrl+Space, which also
# swallows Ctrl+Shift+Space, Alacritty's vi mode
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 60 \
  '<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>48</integer><integer>29</integer><integer>524288</integer></array><key>type</key><string>standard</string></dict></dict>'
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true

step "Starting Karabiner, AeroSpace, borders and AltTab"
open -a Karabiner-Elements
open -a AeroSpace   # start-at-login in aerospace.toml
open -a AltTab
brew services start borders

cat <<'DONE'

Done. Manual steps left:
  1. Karabiner-Elements: allow its driver extension and Input Monitoring
     when macOS asks. If a "Keyboard Setup Assistant" pops up for the PC
     keyboard, press the key it asks for and pick ANSI. Don't change
     System Settings > Keyboard > Modifier Keys: Karabiner does it all.
  2. Privacy & Security > Accessibility: allow AeroSpace and AltTab.
  3. Mission Control: keep a single Desktop. AeroSpace has its own
     workspaces 1-9, shared by all monitors like xmonad.
  4. System Settings > Keyboard > Input Sources: add Japanese. Alt+0
     switches input source.
  5. Log out and back in so the key-repeat settings apply.
  6. Open tmux and press prefix + I to install plugins.
  7. Create ~/.gitconfig with your work email (it isn't in the repo).
DONE
