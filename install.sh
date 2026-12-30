#!/bin/sh
# Sets up Utos on a Mac or on Linux for this user: downloads it, gets Node.js if needed, and tells the browsers where the helper is.
#   curl -fsSL https://raw.githubusercontent.com/Levi-crown/utos-extension/main/install.sh | sh
# Undo: sh ~/Utos/install.sh --uninstall
set -eu

main() {
  name=com.utos.gemini
  case "$(uname -s)" in
    Darwin) os=darwin; base="$HOME/Library/Application Support"; browsers="Google/Chrome:Chromium:Microsoft Edge:BraveSoftware/Brave-Browser:Vivaldi:com.operasoftware.Opera" ;;
    Linux) os=linux; base="${XDG_CONFIG_HOME:-$HOME/.config}"; browsers="google-chrome:chromium:microsoft-edge:BraveSoftware/Brave-Browser:vivaldi:opera" ;;
    *) echo "This script is for macOS and Linux. On Windows, use install.ps1."; exit 1 ;;
  esac
  if [ "${1:-}" = --uninstall ]; then
    each_browser remove
    echo "Removed. You can now remove Utos on the extensions page of your browser and delete its folder."
    exit 0
  fi
  [ "$(id -u)" != 0 ] || [ -n "${UTOS_ROOT:-}" ] || { echo "Run this without sudo: Utos is set up for your own user."; exit 1; }
  for need in curl tar; do command -v $need >/dev/null || { echo "Install $need first, then run this again."; exit 1; }; done

  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  dir="${UTOS_DIR:-$HOME/Utos}"
  echo "Downloading Utos..."
  curl -fsSL "${UTOS_FROM:-https://github.com/Levi-crown/utos-extension/archive/refs/heads/main.tar.gz}" -o "$tmp/utos.tar.gz"
  mkdir -p "$tmp/new" "$dir"
  tar -xzf "$tmp/utos.tar.gz" -C "$tmp/new" --strip-components 1
  [ -f "$tmp/new/extension/manifest.json" ] || { echo "The download is damaged. Run this again."; exit 1; }
  rm -rf "$dir/extension" "$dir/host" # only what this script put there
  cp -R "$tmp/new/extension" "$tmp/new/host" "$tmp/new/LICENSE" "$tmp/new/install.sh" "$dir/"
  chmod +x "$dir/host/host.sh"

  node=$(command -v node || true)
  if [ -z "${UTOS_NODE_TEST:-}" ] && [ -n "$node" ] && [ "$("$node" -p 'process.versions.node.split(".")[0]')" -ge 20 ]; then
    "$node" -p process.execPath > "$dir/host/node-path"
  elif [ ! -x "$dir/node/bin/node" ]; then get_node; fi

  each_browser add
  ext="$dir/extension"
  copied=""
  if [ $os = darwin ] && printf %s "$ext" | pbcopy 2>/dev/null; then copied=" (copied: press Cmd+Shift+G in the file window and paste it)"; fi
  echo
  echo "Utos is ready. One step is left, in your browser:"
  echo "  1. Open chrome://extensions  (Edge: edge://extensions, Brave: brave://extensions)"
  echo "  2. Turn on Developer mode"
  echo "  3. Click Load unpacked and choose this folder$copied:"
  echo "     $ext"
  echo "Already added? Press the reload button on Utos there."
}

get_node() {
  echo "Downloading Node.js (only for Utos, no administrator needed)..."
  case "$(uname -m)" in arm64|aarch64) arch=arm64 ;; x86_64|amd64) arch=x64 ;; *) echo "Install Node.js 20 or newer from https://nodejs.org, then run this again."; exit 1 ;; esac
  from=https://nodejs.org/dist/latest-v24.x
  curl -fsSL $from/SHASUMS256.txt | grep -E "node-v[0-9.]+-$os-$arch\.tar\.gz$" > "$tmp/sum"
  pack=$(awk '{print $2}' "$tmp/sum")
  curl -fsSL "$from/$pack" -o "$tmp/$pack"
  (cd "$tmp" && if command -v sha256sum >/dev/null; then sha256sum -c sum; else shasum -a 256 -c sum; fi) >/dev/null || { echo "The Node.js download is damaged. Run this again."; exit 1; }
  mkdir -p "$tmp/node" "$dir/node/bin"
  tar -xzf "$tmp/$pack" -C "$tmp/node" --strip-components 1
  cp "$tmp/node/bin/node" "$dir/node/bin/node"
  cp "$tmp/node/LICENSE" "$dir/node/"
}

# Chrome is always set up; the others when they are installed.
each_browser() {
  what=$1
  old=$IFS; IFS=:
  for b in $browsers; do
    IFS=$old
    file="$base/$b/NativeMessagingHosts/$name.json"
    if [ "$what" = remove ]; then rm -f "$file"
    elif [ -d "$base/$b" ] || [ "$b" = Google/Chrome ] || [ "$b" = google-chrome ]; then
      mkdir -p "$base/$b/NativeMessagingHosts"
      path=$(printf %s "$dir/host/host.sh" | sed 's/[\\"]/\\&/g')
      printf '{"name":"%s","description":"Utos helper","type":"stdio","path":"%s","allowed_origins":["chrome-extension://khinajdlkmilhdhbbhdcdglkbcncommd/"]}\n' "$name" "$path" > "$file"
    fi
  done
  IFS=$old
}

main "$@"
