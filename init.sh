#!/usr/bin/env bash
# ==============================================================================
# Standalone Zero-Auth Linux Bootstrap Script
# Dynamically installs latest official non-APT releases:
# - Bitwarden CLI (bw) [OSS variant]
# - Betterleaks
# - Lazygit
# - Delta (git-delta)
# - Neovim (nvim)
#
# Base APT packages:
# - openssh-client, ripgrep, wl-clipboard, xclip, git, yadm, tmux, fzf, fd-find, ag, etc.
#
# Detects OS and CPU Architecture (x86_64 vs aarch64/arm64) dynamically.
# Usage: curl -sSL <url> | bash
# ==============================================================================
set -euo pipefail

# 1. System & Architecture Validation
OS="$(uname -s)"
ARCH="$(uname -m)"

if [ "$OS" != "Linux" ]; then
    echo "Error: This bootstrap script only supports Linux (detected: $OS)." >&2
    exit 1
fi

case "$ARCH" in
    x86_64|amd64)
        BW_ARCH_SUFFIX=""
        BL_ARCH="x64"
        LG_ARCH="x86_64"
        DELTA_ARCH="amd64"
        NV_ARCH="x86_64"
        ;;
    aarch64|arm64)
        BW_ARCH_SUFFIX="-arm64"
        BL_ARCH="arm64"
        LG_ARCH="arm64"
        DELTA_ARCH="arm64"
        NV_ARCH="arm64"
        ;;
    *)
        echo "Error: Unsupported CPU architecture: $ARCH" >&2
        exit 1
        ;;
esac

echo "==> Target System: $OS | Architecture: $ARCH"
echo ""
read -r -p "This will install packages and configure system tools. Continue? [y/N] " response </dev/tty || read -r -p "This will install packages and configure system tools. Continue? [y/N] " response
case "$response" in
    [yY][eE][sS]|[yY])
        echo "==> Proceeding with bootstrap..."
        ;;
    *)
        echo "Aborted by user."
        exit 0
        ;;
esac
echo ""

# 2. Base APT Packages (includes openssh-client, ripgrep, build-essential & clipboard utilities)
echo "==> [1/6] Installing base packages via APT..."
sudo apt-get update -y
sudo apt-get install -y --no-install-recommends \
    build-essential \
    bash-completion \
    ca-certificates \
    curl \
    git \
    openssh-client \
    yadm \
    tmux \
    fzf \
    fd-find \
    ripgrep \
    wl-clipboard \
    xclip \
    unzip \
    jq \
    yamllint

# Ensure 'fd' alias/symlink is available if fd-find was installed
if command -v fdfind >/dev/null 2>&1 && ! command -v fd >/dev/null 2>&1; then
    sudo ln -sf "$(command -v fdfind)" /usr/local/bin/fd
fi

# Ensure modern fzf binary (>= 0.63.0) is installed (Debian bookworm apt only has 0.38)
if ! command -v fzf >/dev/null 2>&1 || [ "$(printf '%s\n' "0.63.0" "$(fzf --version | awk '{print $1}')" | sort -V | head -n1)" != "0.63.0" ]; then
    echo "==> Upgrading fzf to latest release..."
    FZF_ARCH="arm64"
    [ "$ARCH" = "x86_64" ] && FZF_ARCH="amd64"
    FZF_URL=$(curl -sL https://api.github.com/repos/junegunn/fzf/releases/latest | jq -r --arg arch "$FZF_ARCH" '.assets[] | select(.name | test("linux_" + $arch + "\\.tar\\.gz$")) | .browser_download_url')
    if [ -n "$FZF_URL" ] && [ "$FZF_URL" != "null" ]; then
        curl -sL "$FZF_URL" | tar -xz -C /tmp
        sudo mv /tmp/fzf /usr/local/bin/fzf
        sudo chmod +x /usr/local/bin/fzf
        echo "    fzf upgraded successfully."
    fi
fi

# 3. Bitwarden CLI (Latest OSS Variant)
echo "==> [2/6] Installing Bitwarden CLI (bw - OSS variant)..."
if ! command -v bw >/dev/null 2>&1; then
    BW_ASSET_URL=$(curl -sL "https://api.github.com/repos/bitwarden/clients/releases?per_page=100" | jq -r --arg suffix "$BW_ARCH_SUFFIX" '
        try (
            [.[] | select(.tag_name? | startswith("cli-"))][0] as $rel |
            ($rel.tag_name | sub("^cli-v"; "")) as $ver |
            $rel.assets[] | select(.name == "bw-oss-linux" + $suffix + "-" + $ver + ".zip") | .browser_download_url
        ) catch empty
    ')
    if [ -z "$BW_ASSET_URL" ] || [ "$BW_ASSET_URL" = "null" ]; then
        echo "Error: Could not resolve latest Bitwarden OSS CLI download URL." >&2
        exit 1
    fi
    echo "    Downloading latest Bitwarden OSS CLI: $BW_ASSET_URL"
    curl -sLo /tmp/bw.zip "$BW_ASSET_URL"
    sudo unzip -o /tmp/bw.zip -d /usr/local/bin/
    sudo chmod +x /usr/local/bin/bw
    rm -f /tmp/bw.zip
    echo "    bw installed successfully."
else
    echo "    bw is already installed."
fi

# Pre-configure Vaultwarden server URL
bw config server "https://vaultwarden.cosmicrocks.dedyn.io" >/dev/null || true

# 4. Betterleaks (Latest Dynamic Release)
echo "==> [3/6] Installing Betterleaks..."
if ! command -v betterleaks >/dev/null 2>&1; then
    BL_ASSET_URL=$(curl -sL https://api.github.com/repos/betterleaks/betterleaks/releases/latest | jq -r --arg arch "$BL_ARCH" '
        try (.assets[] | select(.name | test("linux_" + $arch + "\\.tar\\.gz$"; "i")) | .browser_download_url) catch empty
    ')
    if [ -z "$BL_ASSET_URL" ] || [ "$BL_ASSET_URL" = "null" ]; then
        echo "Error: Could not resolve latest Betterleaks download URL." >&2
        exit 1
    fi
    echo "    Downloading latest Betterleaks: $BL_ASSET_URL"
    curl -sLo /tmp/bl.tar.gz "$BL_ASSET_URL"
    tar -xzf /tmp/bl.tar.gz -C /tmp betterleaks
    sudo mv /tmp/betterleaks /usr/local/bin/betterleaks
    sudo chmod +x /usr/local/bin/betterleaks
    rm -f /tmp/bl.tar.gz
    echo "    betterleaks installed successfully."
else
    echo "    betterleaks is already installed."
fi

# 5. Lazygit (Latest Dynamic Release)
echo "==> [4/6] Installing Lazygit..."
if ! command -v lazygit >/dev/null 2>&1; then
    LG_ASSET_URL=$(curl -sL https://api.github.com/repos/jesseduffield/lazygit/releases/latest | jq -r --arg arch "$LG_ARCH" '
        try (.assets[] | select(.name | test("linux_" + $arch + "\\.tar\\.gz$"; "i")) | .browser_download_url) catch empty
    ')
    if [ -z "$LG_ASSET_URL" ] || [ "$LG_ASSET_URL" = "null" ]; then
        echo "Error: Could not resolve latest Lazygit download URL." >&2
        exit 1
    fi
    echo "    Downloading latest Lazygit: $LG_ASSET_URL"
    curl -sLo /tmp/lg.tar.gz "$LG_ASSET_URL"
    tar -xzf /tmp/lg.tar.gz -C /tmp lazygit
    sudo mv /tmp/lazygit /usr/local/bin/lazygit
    sudo chmod +x /usr/local/bin/lazygit
    rm -f /tmp/lg.tar.gz
    echo "    lazygit installed successfully."
else
    echo "    lazygit is already installed."
fi

# 6. Delta (Latest Dynamic Deb Release)
echo "==> [5/6] Installing Delta (git-delta)..."
if ! command -v delta >/dev/null 2>&1; then
    DELTA_ASSET_URL=$(curl -sL https://api.github.com/repos/dandavison/delta/releases/latest | jq -r --arg arch "$DELTA_ARCH" '
        try (.assets[] | select(.name | test("^git-delta_[0-9.]+_" + $arch + "\\.deb$")) | .browser_download_url) catch empty
    ')
    if [ -z "$DELTA_ASSET_URL" ] || [ "$DELTA_ASSET_URL" = "null" ]; then
        echo "Error: Could not resolve latest Delta deb download URL." >&2
        exit 1
    fi
    echo "    Downloading latest Delta deb: $DELTA_ASSET_URL"
    curl -sLo /tmp/git-delta.deb "$DELTA_ASSET_URL"
    sudo dpkg -i /tmp/git-delta.deb || sudo apt-get install -f -y
    rm -f /tmp/git-delta.deb
    echo "    delta installed successfully."
else
    echo "    delta is already installed."
fi

# 7. Tree-sitter CLI
echo "==> Installing Tree-sitter CLI..."
if ! command -v tree-sitter >/dev/null 2>&1; then
    # Check if tree-sitter-cli is available via APT (e.g. newer Debian/Ubuntu releases)
    if apt-cache show tree-sitter-cli >/dev/null 2>&1; then
        echo "    Installing tree-sitter-cli via APT..."
        sudo apt-get install -y --no-install-recommends tree-sitter-cli
    else
        TS_ARCH="$ARCH"
        [ "$TS_ARCH" = "aarch64" ] && TS_ARCH="arm64"
        echo "    Downloading compatible tree-sitter CLI binary (v0.22.6)..."
        curl -sL "https://github.com/tree-sitter/tree-sitter/releases/download/v0.22.6/tree-sitter-linux-${TS_ARCH}.gz" | gzip -d > /tmp/tree-sitter
        sudo mv /tmp/tree-sitter /usr/local/bin/tree-sitter
        sudo chmod +x /usr/local/bin/tree-sitter
        echo "    tree-sitter binary installed successfully."
    fi
else
    echo "    tree-sitter is already installed."
fi

# 8. Neovim (Direct Release Redirect)
echo "==> [6/6] Installing Neovim..."
if ! command -v nvim >/dev/null 2>&1; then
    NV_ASSET_URL="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NV_ARCH}.tar.gz"
    echo "    Downloading Neovim from direct release redirect: $NV_ASSET_URL"
    curl -sLo /tmp/nvim.tar.gz "$NV_ASSET_URL"
    sudo rm -rf /opt/nvim
    sudo mkdir -p /opt/nvim
    sudo tar -xzf /tmp/nvim.tar.gz -C /opt/nvim --strip-components=1
    sudo ln -sf /opt/nvim/bin/nvim /usr/local/bin/nvim
    rm -f /tmp/nvim.tar.gz
    echo "    neovim installed successfully."
else
    echo "    neovim is already installed."
fi

echo ""
echo "===================================================================="
echo " Bootstrap finished successfully!"
echo ""
echo " Next steps to load your dotfiles on this new machine:"
echo "   1. bw login"
echo "   2. export BW_SESSION=\$(bw unlock --raw)"
echo "   3. eval \$(ssh-agent -s)"
echo "   4. bw get item id_git_ry | jq -r '(.sshKey.privateKey // .notes)' | ssh-add -"
echo "   5. yadm clone git@github.com:rhyeung/dotfiles.git"
echo "===================================================================="
