#!/usr/bin/env bash
# Install bwrap sandbox wrappers for npm, pip, and bun.
#
# What this does:
#   - Copies wrapper scripts to ~/.local/sandbox/bin/
#   - Creates pip3/pip3.x symlinks
#   - Adds ~/.local/sandbox/bin to the front of PATH in your shell config
#
# Requirements:
#   - bubblewrap (bwrap) — pacman -S bubblewrap  (already present if Flatpak is installed)
#   - mise — for Node and Python runtime management
#   - Arch Linux with systemd (resolv.conf symlink handling is Arch/systemd-specific)

set -euo pipefail

SANDBOX_BIN="$HOME/.local/sandbox/bin"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Checking dependencies..."
if ! command -v bwrap &>/dev/null; then
  echo "ERROR: bubblewrap not found. Install with: sudo pacman -S bubblewrap"
  exit 1
fi
if ! command -v mise &>/dev/null; then
  echo "WARNING: mise not found. npm and pip wrappers need mise to resolve runtime paths."
  echo "         Install mise: https://mise.jdx.dev"
fi

echo "==> Installing wrappers to $SANDBOX_BIN..."
mkdir -p "$SANDBOX_BIN"
cp "$SCRIPT_DIR/bin/npm" "$SANDBOX_BIN/npm"
cp "$SCRIPT_DIR/bin/bun" "$SANDBOX_BIN/bun"
cp "$SCRIPT_DIR/bin/pip" "$SANDBOX_BIN/pip"
chmod +x "$SANDBOX_BIN/npm" "$SANDBOX_BIN/bun" "$SANDBOX_BIN/pip"

# pip symlinks — wrapper uses $0 to resolve the right shim name
ln -sf pip "$SANDBOX_BIN/pip3"
PYTHON_VER=$(python --version 2>/dev/null | grep -oP '\d+\.\d+' | head -1 || true)
if [ -n "$PYTHON_VER" ]; then
  ln -sf pip "$SANDBOX_BIN/pip$PYTHON_VER"
  echo "    Created pip, pip3, pip$PYTHON_VER"
else
  echo "    Created pip, pip3"
fi

echo "==> Checking PATH..."
BASHRC="$HOME/.bashrc"
PATH_LINE='export PATH="$HOME/.local/sandbox/bin:$PATH"'

if grep -qF 'sandbox/bin' "$BASHRC" 2>/dev/null; then
  echo "    PATH entry already present in $BASHRC — skipping."
else
  echo "" >> "$BASHRC"
  echo "# Sandbox wrappers — must come AFTER omarchy/mise PATH setup to win" >> "$BASHRC"
  echo "$PATH_LINE" >> "$BASHRC"
  echo "    Added PATH entry to $BASHRC"
fi

echo ""
echo "Done. Open a new shell (or: source ~/.bashrc) then verify:"
echo "  which npm   # should show $SANDBOX_BIN/npm"
echo "  which pip   # should show $SANDBOX_BIN/pip"
echo "  which bun   # should show $SANDBOX_BIN/bun"
