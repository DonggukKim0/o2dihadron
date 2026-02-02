#!/bin/bash
# Setup script for ALICE O2Physics environment on macOS (Apple Silicon)
# Source this before compiling: source setup_o2.sh

# Exit if the script is run (it must be sourced to affect the current shell)
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Please source this script instead of executing it:"
    echo "  source setup_o2.sh"
    exit 1
fi

# Helper to prepend a path segment if the directory exists and is not already present
prepend_path() {
    local var="$1"
    local dir="$2"
    local current
    [ -d "$dir" ] || return 0
    eval "current=\${$var:-}"
    case ":$current:" in *":$dir:"*) return 0 ;; esac
    if [ -z "$current" ]; then
        eval "export $var=\"$dir\""
    else
        eval "export $var=\"$dir:$current\""
    fi
}

# macOS Apple Silicon defaults
export ALIBUILD_WORK_DIR="${ALIBUILD_WORK_DIR:-$HOME/alice/sw}"
export ALIBUILD_ARCH="${ALIBUILD_ARCH:-osx_arm64}"
SW_BASE="$ALIBUILD_WORK_DIR/$ALIBUILD_ARCH"

# Module / package tags (override if you need a different build)
# Try several O2Physics module names for convenience
O2_MODULE="${O2_MODULE:-}"
ROOT_TAG="${ROOT_TAG:-latest-master-o2}"
PYTHIA_TAG="${PYTHIA_TAG:-latest-master-o2}"

echo "Using ALIBUILD_WORK_DIR=$ALIBUILD_WORK_DIR (arch: $ALIBUILD_ARCH)"

if ! command -v alienv >/dev/null 2>&1; then
    echo "Error: alienv not found. Install aliBuild or adjust ALIBUILD_WORK_DIR."
    return 1
fi

# If already inside an alienv session with O2Physics loaded, reuse it
if [[ -z "${ALIENV_MODULES:-}" || "$ALIENV_MODULES" != *"O2Physics/"* ]]; then
    # Resolve module candidates
    if [ -n "$O2_MODULE" ]; then
        O2_MODULE_CANDIDATES="$O2_MODULE"
    else
        O2_MODULE_CANDIDATES="O2Physics/latest-master-o2 O2Physics/latest O2Physics/master-local1"
    fi

    O2_LOADED=
    for mod in $O2_MODULE_CANDIDATES; do
        echo "Loading $mod with alienv..."
        if eval "$(alienv --work-dir "$ALIBUILD_WORK_DIR" --architecture "$ALIBUILD_ARCH" printenv "$mod")"; then
            O2_MODULE="$mod"
            O2_LOADED=1
            break
        else
            echo "Warning: $mod not available, trying next..."
        fi
    done

    if [ -z "$O2_LOADED" ]; then
        echo "Error: Failed to load any of: $O2_MODULE_CANDIDATES"
        echo "Make sure the module exists under $SW_BASE and environment-modules is installed."
        return 1
    fi
else
    # Keep existing module context if user already sourced alienv before re-sourcing this script
    O2_MODULE="${O2_MODULE:-$(echo "$ALIENV_MODULES" | tr ' ' '\n' | grep 'O2Physics/' | head -n1)}"
    echo "O2Physics already loaded via alienv ($ALIENV_MODULES); reusing existing environment."
fi

# Ensure ROOT from the alibuild stack is preferred
if [[ -z "${ROOTSYS:-}" ]]; then
    ROOTSYS="$SW_BASE/ROOT/$ROOT_TAG"
fi
prepend_path PATH "$ROOTSYS/bin"
prepend_path DYLD_LIBRARY_PATH "$ROOTSYS/lib"
export ROOTSYS

# PYTHIA8 from the alibuild stack (fallback if alienv did not set it)
if [[ -z "${PYTHIA8:-}" ]]; then
    PYTHIA8="$SW_BASE/pythia/$PYTHIA_TAG"
fi
if [[ -d "$PYTHIA8" ]]; then
    export PYTHIA8
    [[ -z "${PYTHIA8DATA:-}" && -d "$PYTHIA8/share/Pythia8/xmldoc" ]] && export PYTHIA8DATA="$PYTHIA8/share/Pythia8/xmldoc"
    prepend_path DYLD_LIBRARY_PATH "$PYTHIA8/lib"
fi

# Strip Homebrew libs to avoid Boost / ROOT symbol conflicts
if [[ -n "${DYLD_LIBRARY_PATH:-}" && "$DYLD_LIBRARY_PATH" == *"/opt/homebrew"* ]]; then
    echo "Stripping Homebrew library paths from DYLD_LIBRARY_PATH to avoid conflicts..."
    DYLD_LIBRARY_PATH=$(echo "$DYLD_LIBRARY_PATH" | tr ':' '\n' | grep -v '/opt/homebrew' | tr '\n' ':' | sed 's/:$//')
    export DYLD_LIBRARY_PATH
fi

echo ""
echo "Environment setup complete:"
echo "  ALIBUILD_WORK_DIR: $ALIBUILD_WORK_DIR"
echo "  Module: $O2_MODULE"
echo "  ROOTSYS: ${ROOTSYS:-unset} (root-config: $(root-config --version 2>/dev/null || echo 'n/a'))"
echo "  PYTHIA8: ${PYTHIA8:-unset}"
echo "  PYTHIA8DATA: ${PYTHIA8DATA:-unset}"
echo ""
