# sandbox-wrappers

Bubblewrap-based sandbox wrappers for `npm`, `pip`, and `bun` on Arch Linux.

Running `npm install` on bare metal means every package's postinstall script runs as you, with full access to your home directory. In 2025, hundreds of thousands of malicious npm/pip packages were published targeting developer credentials. This repo makes those commands safe by default.

## How it works

Each wrapper intercepts the real command and runs it inside a [bubblewrap](https://github.com/containers/bubblewrap) sandbox with a minimal filesystem view:

| What's visible | Access |
|---|---|
| `/usr`, `/etc` | read-only (runtime, SSL certs, DNS config) |
| `/run/systemd/resolve` | read-only (DNS — resolv.conf symlinks here on Arch) |
| `~/.local/share/mise/installs/<tool>/` | read-only (the runtime binary) |
| `~/.npm` / `~/.cache/pip` / `~/.bun/install/cache` | read-write (package cache) |
| `$PWD` | read-write (your project) |

**Everything else in `$HOME` is invisible** — `~/.ssh`, `~/.aws`, `~/.gitconfig`, `~/.config`, browser data, shell history. A malicious postinstall script cannot read or exfiltrate any of it.

## Requirements

- **Arch Linux** with systemd (the `/run/systemd/resolve` mount is Arch/systemd-specific — other distros may need adjustment)
- **bubblewrap** — `sudo pacman -S bubblewrap` (already present if Flatpak is installed)
- **mise** — for Node and Python runtime management ([install](https://mise.jdx.dev))

## Install

```bash
git clone https://github.com/YOUR_USERNAME/sandbox-wrappers.git
cd sandbox-wrappers
./setup.sh
source ~/.bashrc
```

Verify:
```bash
which npm   # → ~/.local/sandbox/bin/npm
which pip   # → ~/.local/sandbox/bin/pip
which bun   # → ~/.local/sandbox/bin/bun
```

## Usage

Drop-in replacement — use normally:

```bash
npm install
bun install
pip install requests   # must be inside a venv (see below)
```

### pip requires a virtualenv

Without an active venv, `pip install` will fail — the mise Python installation is read-only inside the sandbox, and `~/.local/lib` is hidden. This is intentional.

```bash
python -m venv .venv
source .venv/bin/activate
pip install <package>
```

### Escape hatches

```bash
# Private npm package needing git+ssh:// deps
SANDBOX_EXPOSE_SSH=1 npm install

# Install from lockfile only, no network
SANDBOX_NO_NET=1 npm install

# Bypass entirely (emergency use)
~/.local/share/mise/shims/npm install
```

## Adding a new wrapper

See `bin/npm` as the template. The pattern is always:

1. Resolve the real binary path outside bwrap (mise shims don't work inside — `~/.config/mise` is hidden)
2. `--tmpfs $HOME` to blank the home dir
3. Bind back only what the tool needs
4. Place in `~/.local/sandbox/bin/` — it's already in PATH

## Design notes

- Uses `--tmpfs $HOME` rather than `--ro-bind / /` + selective tmpfs overlays. The latter blocks writes but still allows reads of sensitive files. The former makes them invisible entirely.
- `/etc/resolv.conf` on Arch/systemd is a symlink to `/run/systemd/resolve/stub-resolv.conf`. Without explicitly mounting `/run/systemd/resolve`, DNS breaks inside the sandbox.
- mise shims read `~/.config/mise/config.toml` to resolve the active runtime version. Since that path is hidden, wrappers call `mise which <tool>` before entering bwrap to get the real binary path directly.
- Wrappers follow mise version changes automatically — no updates needed when you run `mise use node@X`.
