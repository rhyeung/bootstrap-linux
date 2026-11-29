# bootstrap-linux

Lightweight automated bootstrap script for Linux development environments (Debian / Ubuntu / Crostini).

Supports both `x86_64` and `aarch64` architectures.

## What It Installs

### APT Packages
- **Core build & utils**: `build-essential`, `ca-certificates`, `curl`, `git`, `openssh-client`, `unzip`, `jq`, `yamllint`, `bash-completion`
- **Productivity & navigation**: `tmux`, `fzf` (auto-upgraded if system package is outdated), `ripgrep`, `fd-find`
- **Clipboard utilities**: `wl-clipboard`, `xclip`
- **Dotfiles**: `yadm`

### Standalone Release Binaries
- **Bitwarden CLI (`bw`)**: Latest OSS variant with pre-configured server endpoint
- **Betterleaks**: Automated git pre-commit secret detection
- **Lazygit**: Terminal UI for git commands
- **Delta (`git-delta`)**: Syntax-highlighting pager for git, diff, and grep output (installed via `.deb`)
- **Tree-sitter CLI**: Architecture-compatible parser generator binary
- **Neovim**: Latest release binary tarball

## Usage

```bash
curl -sSL https://raw.githubusercontent.com/rhyeung/bootstrap-linux/main/init.sh | bash
```

Or clone and run locally:

```bash
git clone git@github.com:rhyeung/bootstrap-linux.git
cd bootstrap-linux
./init.sh
```

## License

[MIT](LICENSE)
