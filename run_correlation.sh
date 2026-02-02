#!/bin/bash

# Script to run correlation analysis on generated PYTHIA event files
# Usage: ./run_correlation.sh [options]
# Example: ./run_correlation.sh -f output/input_trees_gluon_only_144000000evt.txt -o output_corr_gluon.root -m 5 -p 1

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default parameters
FILELIST=""
OUTPUT_ROOT=""
MIXED_EVENTS=5       # cfgNoOfMixedEvents in JCorrAnalysisRun3
PT_ORDER=1           # cfgPtOrder in JCorrAnalysisRun3 (1=enforce pt(trig)>pt(assoc))
MASS_AXIS=0          # cfgMassAxis (0=hadron, 1=D0)
USE_TRUE_D0=0        # cfgUseTrueD0 (only used if MASS_AXIS=1)
MODEL="WS"           # model ("WS" or "AC")
DELTA_ETA_BINS=120   # cfgDeltaEtaBins
DELTA_PHI_BINS=72    # cfgDeltaPhiBins

# Function to print usage
print_usage() {
    echo "Usage: $0 [options]"
    echo ""
    echo "Options:"
    echo "  -f, --filelist FILE        Input file list (required)"
    echo "  -o, --output FILE          Output ROOT file (required)"
    echo "  -m, --mixed N              Number of mixed events per event (default: 5)"
    echo "  -p, --pt-order [0|1]       Enforce pt(trigger) > pt(assoc) (default: 1)"
    echo "  -a, --mass-axis [0|1]      Use mass axis / D0 mode (default: 0)"
    echo "  -u, --use-true-d0 N        True D0 selection if mass-axis=1 (0/1/2/3; default: 0)"
    echo "  -M, --model NAME           Multiplicity model: WS or AC (default: WS)"
    echo "      --deta-bins N          Number of Δη bins (default: 120)"
    echo "      --dphi-bins N          Number of Δφ bins (default: 72)"
    echo "  -h, --help                 Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 -f output/input_trees_gluon_only_144000000evt.txt -o output_corr_gluon.root"
    echo "  $0 -f output/input_trees_all_hadrons_144000000evt.txt -o output_corr_all.root -m 5 -p 1"
    echo "  $0 -f filelist.txt -o d0_corr.root -a 1 -u 3 -M AC --deta-bins 160 --dphi-bins 90"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -f|--filelist)
            FILELIST="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_ROOT="$2"
            shift 2
            ;;
        -m|--mixed)
            MIXED_EVENTS="$2"
            shift 2
            ;;
        -p|--pt-order)
            PT_ORDER="$2"
            shift 2
            ;;
        -a|--mass-axis)
            MASS_AXIS="$2"
            shift 2
            ;;
        -u|--use-true-d0)
            USE_TRUE_D0="$2"
            shift 2
            ;;
        -M|--model)
            MODEL="$2"
            shift 2
            ;;
        --deta-bins)
            DELTA_ETA_BINS="$2"
            shift 2
            ;;
        --dphi-bins)
            DELTA_PHI_BINS="$2"
            shift 2
            ;;
        -h|--help)
            print_usage
            exit 0
            ;;
        *)
            echo -e "${RED}Error: Unknown option $1${NC}"
            print_usage
            exit 1
            ;;
    esac
done

# Check required parameters
if [ -z "$FILELIST" ] || [ -z "$OUTPUT_ROOT" ]; then
    echo -e "${RED}Error: Both --filelist and --output are required${NC}"
    print_usage
    exit 1
fi

# Check if filelist exists
if [ ! -f "$FILELIST" ]; then
    echo -e "${RED}Error: File list not found: $FILELIST${NC}"
    exit 1
fi

# Get absolute path of filelist
FILELIST=$(cd "$(dirname "$FILELIST")" && pwd)/$(basename "$FILELIST")

# Check if filelist is not empty
if [ ! -s "$FILELIST" ]; then
    echo -e "${RED}Error: File list is empty: $FILELIST${NC}"
    exit 1
fi

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Correlation Analysis Configuration${NC}"
echo -e "${GREEN}========================================${NC}"
echo "File list:        $FILELIST"
echo "Number of files:  $(wc -l < $FILELIST)"
echo "Output file:      $OUTPUT_ROOT"
echo "Mixed events:     $MIXED_EVENTS"
echo "pT ordering:      $PT_ORDER"
echo "Mass axis:        $MASS_AXIS"
echo "Use true D0:      $USE_TRUE_D0"
echo "Model:            $MODEL"
echo "Δη bins:          $DELTA_ETA_BINS"
echo "Δφ bins:          $DELTA_PHI_BINS"
echo ""

# Check if any of the input files exist
echo -e "${YELLOW}Checking input files...${NC}"
FIRST_FILE=$(head -n 1 "$FILELIST")
if [ ! -f "$FIRST_FILE" ]; then
    echo -e "${RED}Error: First file in list does not exist: $FIRST_FILE${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Input files verified${NC}"
echo ""

# Get script directory and ensure we're in o2dihadron
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"
echo -e "${YELLOW}Working directory: $(pwd)${NC}"
echo ""

# Create results directory if it doesn't exist
RESULTS_DIR="results"
mkdir -p "$RESULTS_DIR"

# Source O2Physics environment
SETUP_SCRIPT="setup_o2.sh"
if [ ! -f "$SETUP_SCRIPT" ]; then
    echo -e "${RED}Error: O2 setup script not found: $SETUP_SCRIPT${NC}"
    exit 1
fi

echo -e "${YELLOW}Sourcing O2Physics environment...${NC}"
source "$SETUP_SCRIPT"
echo -e "${GREEN}✓ O2Physics environment loaded${NC}"
echo ""

# Check if JCorrAnalysisRun3 exists
if [ ! -f "./JCorrAnalysisRun3" ]; then
    echo -e "${RED}Error: JCorrAnalysisRun3 executable not found${NC}"
    echo "Please compile it first with: cd o2dihadron && make"
    exit 1
fi

# Prepend results directory to output file if not already there
if [[ "$OUTPUT_ROOT" != /* ]] && [[ "$OUTPUT_ROOT" != results/* ]]; then
    OUTPUT_ROOT="${RESULTS_DIR}/${OUTPUT_ROOT}"
fi

# Run correlation analysis
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Starting Correlation Analysis${NC}"
echo -e "${GREEN}========================================${NC}"
START_TIME=$(date +%s)

echo "Command: ./JCorrAnalysisRun3 $FILELIST $OUTPUT_ROOT $MIXED_EVENTS $PT_ORDER $MASS_AXIS $USE_TRUE_D0 $MODEL $DELTA_ETA_BINS $DELTA_PHI_BINS"
echo ""

./JCorrAnalysisRun3 "$FILELIST" "$OUTPUT_ROOT" "$MIXED_EVENTS" "$PT_ORDER" "$MASS_AXIS" "$USE_TRUE_D0" "$MODEL" "$DELTA_ETA_BINS" "$DELTA_PHI_BINS"

END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))
HOURS=$((ELAPSED / 3600))
MINUTES=$(((ELAPSED % 3600) / 60))
SECONDS=$((ELAPSED % 60))

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Correlation Analysis Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
printf "Runtime: %02d:%02d:%02d\n" $HOURS $MINUTES $SECONDS
echo "Output file: $OUTPUT_ROOT"

# Check if output file was created (check for both .root and .root.root)
if [ -f "$OUTPUT_ROOT" ]; then
    FILESIZE=$(ls -lh "$OUTPUT_ROOT" | awk '{print $5}')
    echo "File size: $FILESIZE"
    echo -e "${GREEN}✓ Output file successfully created${NC}"
elif [ -f "${OUTPUT_ROOT}.root" ]; then
    OUTPUT_ROOT="${OUTPUT_ROOT}.root"
    FILESIZE=$(ls -lh "$OUTPUT_ROOT" | awk '{print $5}')
    echo "File size: $FILESIZE"
    echo -e "${GREEN}✓ Output file successfully created (as ${OUTPUT_ROOT})${NC}"
else
    echo -e "${RED}✗ Warning: Output file not found${NC}"
    echo "Looked for: $OUTPUT_ROOT and ${OUTPUT_ROOT}.root"
    exit 1
fi

echo ""
echo "You can analyze the results with ROOT:"
echo "  root -l $OUTPUT_ROOT"
