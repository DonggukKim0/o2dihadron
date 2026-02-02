#!/bin/bash
# Comprehensive environment setup for compiling in container with O2Physics

# Base paths
export ALIBUILD_WORK_DIR=/users/dojkim/alice/sw
export ALIBUILD_ARCH=ubuntu2204_x86-64
export SW_BASE=/users/dojkim/alice/sw/ubuntu2204_x86-64

# Main packages
export O2PHYSICS_ROOT=$SW_BASE/O2Physics/latest
export O2_ROOT=$SW_BASE/O2/latest
export FAIRLOGGER_ROOT=$SW_BASE/FairLogger/latest
export FMT_ROOT=$SW_BASE/fmt/latest
export ROOTSYS=$SW_BASE/ROOT/latest

# Build toolchain (CRITICAL - must be first in LD_LIBRARY_PATH)
export GCC_TOOLCHAIN=$SW_BASE/GCC-Toolchain/latest

# Build comprehensive LD_LIBRARY_PATH with all O2Physics dependencies
# GCC must come FIRST to override system libraries
export LD_LIBRARY_PATH=$GCC_TOOLCHAIN/lib64:$GCC_TOOLCHAIN/lib

# Add all dependency libraries from O2Physics build
# Automatically find all package/version/lib directories
for pkg_dir in $SW_BASE/*/; do
    pkg_name=$(basename "$pkg_dir")
    # Find all version directories within each package
    for ver_dir in "$pkg_dir"*/; do
        if [ -d "$ver_dir/lib" ]; then
            export LD_LIBRARY_PATH="$ver_dir/lib:$LD_LIBRARY_PATH"
        fi
        if [ -d "$ver_dir/lib64" ]; then
            export LD_LIBRARY_PATH="$ver_dir/lib64:$LD_LIBRARY_PATH"
        fi
    done
done

# Add main O2Physics packages
export LD_LIBRARY_PATH=$ROOTSYS/lib:$O2_ROOT/lib:$O2PHYSICS_ROOT/lib:$FAIRLOGGER_ROOT/lib:$FMT_ROOT/lib:$LD_LIBRARY_PATH

# Update PATH
export PATH=$ROOTSYS/bin:$GCC_TOOLCHAIN/bin:$PATH

# Also set LIBRARY_PATH for compile-time linking
export LIBRARY_PATH=$LD_LIBRARY_PATH

echo "Environment configured:"
echo "  GCC: $GCC_TOOLCHAIN"
echo "  ROOT: $(root-config --version 2>/dev/null || echo 'ERROR')"
echo "  O2: $O2_ROOT"
echo "  O2Physics: $O2PHYSICS_ROOT"
echo ""
echo "LD_LIBRARY_PATH and LIBRARY_PATH set with all dependencies"
echo ""
echo "Ready to compile: make clean && make"
