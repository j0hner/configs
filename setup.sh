#!/usr/bin/env bash

set -Eeuo pipefail

# --------------------------------------------------
# Colors and output
# --------------------------------------------------

if [[ -t 1 ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[0;33m'
    BOLD='\033[0;36m'
    RESET='\033[0m'
else
    RED=''
    GREEN=''
    YELLOW=''
    BOLD=''
    RESET=''
fi

PACKAGES=(
    git
    neovim
    tmux
    yazi
    unzip
    grep
    curl
    wget
    ripgrep
    fd-find
	fzf
)

info() {
    echo -e "$1..."
}

success() {
    echo -e "-> ${BOLD}${GREEN}$1${RESET}"
}

warning() {
    echo -e "-> ${BOLD}${YELLOW}$1${RESET}"
}

error() {
    echo -e "-> ${BOLD}${RED}$1${RESET}"
}

run() {
    local description="$1"
    shift

    if "$@" >/dev/null 2>&1; then
        success "$description"
    else
        error "$description failed"
        exit 1
    fi
}

# --------------------------------------------------
# User and environment
# --------------------------------------------------

if [[ "$EUID" -ne 0 ]]; then
    error "Please run this script using sudo."
    exit 1
fi

REAL_USER="${SUDO_USER:-root}"
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
REAL_GROUP="$(id -gn "$REAL_USER")"

if [[ -z "$REAL_HOME" || ! -d "$REAL_HOME" ]]; then
    error "Invalid user home directory"
    exit 1
fi

export HOME="$REAL_HOME"

CONFIG_DIR="$REAL_HOME/.config"


# --------------------------------------------------
# Package installation
# --------------------------------------------------

info "Updating package repositories..."
run "Package repository update" apt-get update -y

PACKAGE_FAILED=0

for package in "${PACKAGES[@]}"; do
    printf "Installing %s\n" "$package"

    if apt-get install -y "$package" >/dev/null 2>&1; then
        success "Success"
    else
        error "Failed"
        ((PACKAGE_FAILED += 1))
    fi
done

if (( PACKAGE_FAILED > 0 )); then
    error "$PACKAGE_FAILED package(s) failed to install"
    exit 1
fi

if command -v oh-my-posh >/dev/null 2>&1; then
    warning "Oh My Posh already installed. Skipping"
else
    run "Oh My Posh installation" \
        bash -c 'curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d /usr/bin'
fi

info "Upgrading packages..."
run "Package upgrade" apt-get upgrade -y

# --------------------------------------------------
# Clone configuration repository
# --------------------------------------------------

info "Cloning configurations..."

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

run "Cloning configuration repository" \
    git clone -q https://github.com/j0hner/configs "$TEMP_DIR/configs"

cd "$TEMP_DIR/configs"

# --------------------------------------------------
# Neovim
# --------------------------------------------------

info "Applying Neovim configuration..."

if [[ -d "$CONFIG_DIR/nvim" ]]; then
    warning "Neovim configuration already exists. Skipping"
else
    mkdir -p "$CONFIG_DIR"

    EXTRACT_DIR="$TEMP_DIR/nvim"
    mkdir -p "$EXTRACT_DIR"

    run "Extracting Neovim configuration" \
        unzip -q ./nvim.zip -d "$EXTRACT_DIR"

    if [[ -d "$EXTRACT_DIR/nvim" ]]; then
        run "Applying Neovim configuration" \
            cp -a "$EXTRACT_DIR/nvim" "$CONFIG_DIR/"
    else
        mkdir -p "$CONFIG_DIR/nvim"
        run "Applying Neovim configuration" \
            cp -a "$EXTRACT_DIR/." "$CONFIG_DIR/nvim/"
    fi

    run "Setting Neovim ownership" \
        chown -R "$REAL_USER:$REAL_GROUP" "$CONFIG_DIR/nvim"
fi

# --------------------------------------------------
# Tmux
# --------------------------------------------------

info "Applying tmux configuration..."

run "Copying tmux configuration" \
    cp ./.tmux.conf "$REAL_HOME/.tmux.conf"

run "Setting tmux configuration ownership" \
    chown "$REAL_USER:$REAL_GROUP" "$REAL_HOME/.tmux.conf"

if tmux has-session 2>/dev/null; then
    run "Reloading tmux configuration" \
        tmux source-file "$REAL_HOME/.tmux.conf"
else
    warning "Tmux is not running. Configuration will load on startup"
fi

# --------------------------------------------------
# Oh My Posh
# --------------------------------------------------

info "Applying Oh My Posh configuration..."

mkdir -p "$CONFIG_DIR"

run "Copying Oh My Posh configuration" \
    cp ./J0hner-prompt.json "$CONFIG_DIR/J0hner-prompt.json"

run "Setting Oh My Posh configuration ownership" \
    chown "$REAL_USER:$REAL_GROUP" "$CONFIG_DIR/J0hner-prompt.json"

BASHRC="$REAL_HOME/.bashrc"

if grep -Fq 'oh-my-posh init bash' "$BASHRC" 2>/dev/null; then
    warning "Oh My Posh initialization already exists. Skipping"
else
    {
        echo ''
        echo '# AUTO GENERATED OH-MY-POSH SETUP'
        echo 'eval "$(oh-my-posh init bash --config "$HOME/.config/J0hner-prompt.json")"'
    } >> "$BASHRC"

    run "Setting bashrc ownership" \
        chown "$REAL_USER:$REAL_GROUP" "$BASHRC"

    success "Added Oh My Posh initialization to bashrc"
fi

if grep -Fq '# AUTO GENERATED ALIASES' "$BASHRC" 2>/dev/null; then
	warning "Custom aliases found. Skipping"
else
	printf "# AUTO GENERATED ALIASES\n# the preceding line is used as a flag" >> "$BASHRC"
	cat "$TEMP_DIR/aliases" >> "$BASHRC"
	success "Added aliases"
fi

# --------------------------------------------------
# Finish
# --------------------------------------------------

echo
info "--------------------------------"
success "Installation completed successfully"
info "Restart your terminal to apply changes"
info "--------------------------------"

