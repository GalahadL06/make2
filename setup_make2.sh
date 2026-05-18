#!/bin/bash

# Stop on any error
set -e

echo "==========================================================="
echo "  Android Legacy Kernel Build Environment Setup (Py2 & GCC) "
echo "==========================================================="

# Ensure the script is not run as root to prevent environment variable issues
if [ "$EUID" -eq 0 ]; then
  echo "Don't run this script as root!"
  echo "Run './setup_legacy_env.sh' instead."
  exit 1
fi

# 1. Initialize 32-bit support and standard dependencies
echo -e "\n▶ [1/4] Initializing 32-bit support and standard dependencies..."

sudo dpkg --add-architecture i386
sudo apt-get update

# Define the list of standard packages to install
STANDARD_PKGS=(
    "bison" "flex" "bc" "lzop" "build-essential" "libelf-dev" "ccache"
    "libc6:i386" "libstdc++6:i386" "zlib1g:i386" "wget" "curl"
)

# Batch install
sudo apt-get install -y "${STANDARD_PKGS[@]}"


# ---------------------------------------------------------
# 2. Legacy libraries detection and installation
# ---------------------------------------------------------
echo -e "\n▶ [2/4] Detecting and installing legacy packages removed from modern Ubuntu..."

# Define a function, used to detect and download/install .deb files from legacy repositories
install_legacy_deb() {
    local PKG_NAME=$1
    local URL=$2

    if dpkg -l | grep -qw "$PKG_NAME"; then
        echo "$PKG_NAME is already installed, skipping."
    else
        echo "$PKG_NAME not found, downloading from legacy repository..."
        
        if ! wget -q --show-progress -O "/tmp/${PKG_NAME}.deb" "$URL"; then
            echo "Error: Failed to download $PKG_NAME! It might be a network issue or the link is no longer valid."
            echo "Attempted download link: $URL"
            exit 1
        fi
        
        # Install the downloaded .deb file, and try to fix any dependency issue.
        sudo dpkg -i "/tmp/${PKG_NAME}.deb" || sudo apt-get install --fix-broken -y
        rm -f "/tmp/${PKG_NAME}.deb"
        echo "$PKG_NAME installed successfully."
    fi
}

# Use source from archive Ubuntu to ensure the packages are compatible with current system
URL_LIBSSL="http://archive.ubuntu.com/ubuntu/pool/main/o/openssl/libssl1.1_1.1.1f-1ubuntu2_amd64.deb"
URL_LIBTINFO="http://archive.ubuntu.com/ubuntu/pool/universe/n/ncurses/libtinfo5_6.3-2_amd64.deb"
URL_LIBNCURSES="http://archive.ubuntu.com/ubuntu/pool/universe/n/ncurses/libncurses5_6.3-2_amd64.deb"
install_legacy_deb "libssl1.1" "$URL_LIBSSL"
install_legacy_deb "libtinfo5" "$URL_LIBTINFO"
install_legacy_deb "libncurses5" "$URL_LIBNCURSES"


# ---------------------------------------------------------
# 3. Inject virtual environment and compilation functions into ~/.bashrc
# ---------------------------------------------------------
echo -e "\n▶ [3/4] Configuring ~/.bashrc for compilation environment..."

BASHRC_FILE="$HOME/.bashrc"

# Clean up any existing legacy environment configurations to avoid duplicates
sed -i '/# ====== Legacy Android Compiling Environment ======/,/^    }/d' "$BASHRC_FILE"

# Inject the new environment setup and compile2 function into .bashrc
cat << 'EOF' >> "$BASHRC_FILE"
# ====== Legacy Android Compiling Environment ======
compile2() {
    # 1. Activate Python 2 environment
    source ~/miniconda3/etc/profile.d/conda.sh
    conda activate py2

    # 2. Add toolchain to system PATH
    export PATH="$HOME/toolchains/aarch64-linux-android-4.9/bin:$HOME/toolchains/arm-linux-androideabi-4.9/bin:$PATH"

    # 3. Export base variables
    export ARCH="arm64"
    export CROSS_COMPILE="aarch64-linux-android-"
    export CROSS_COMPILE_ARM32="arm-linux-androideabi-"

    # 4. Define make2
    # "$@" represents any additional arguments passed to the function (e.g., -j4, clean, etc.)
    make2() {
        make ARCH=arm64 \
            CROSS_COMPILE="$HOME/toolchains/aarch64-linux-android-4.9/bin/aarch64-linux-android-" \
            CROSS_COMPILE_ARM32="$HOME/toolchains/arm-linux-androideabi-4.9/bin/arm-linux-androideabi-" \
            HOSTCFLAGS="-fcommon" \
            CCACHE_DISABLE=1 \
            "$@"
    }
    export -f make2

    # 5. Print status panel
    echo "================================================="
    echo "Legacy Android Compiling Environment loaded successfully!"
    echo "================================================="
    echo "use make2 instead of make to compile your Android kernel."
    echo "  (it has automatically mounted all absolute paths, -fcommon patches, and anti-error mechanisms)"
    echo "================================================="
    echo "Usage Examples:"
    echo "  1. Deep Clean ->  make2 clean && make2 mrproper"
    echo "  2. Generate Configuration ->  make2 msm8994-perf_defconfig"
    echo "  3. Start Compilation ->  make2 -j4"
    echo "  4. Exit Environment ->  conda deactivate"
    echo "================================================="
    }
EOF

# Finish
echo -e "\n▶ [4/4] Completed!"
echo "==========================================================="
echo " CConfiguration has been added to your ~/.bashrc file."
echo " To make the configuration take effect immediately, please run:"
echo -e "\033[1;32m      source ~/.bashrc\033[0m"
echo -e " Type \033[1;32mcompile2\033[0m to activate the environment."
echo "==========================================================="