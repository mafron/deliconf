#!/bin/bash

# --- Configuration ---
# Colors (set to empty if not supported or for file output)
if [ -t 1 ] && [ -z "${OUTPUT_FILE}" ]; then
    C_GREEN='\e[32m'
    C_RED='\e[31m'
    C_RESET='\e[0m'
else
    C_GREEN=''
    C_RED=''
    C_RESET=''
fi

# --- Default values ---
VERBOSE=false
RECURSIVE=false
OUTPUT_FILE=""

# --- Functions ---
usage() {
    echo "Usage: $0 <list> <directory> [options]"
    echo "Options:"
    echo "  -v: Verbose output"
    echo "  -r: Recursive search"
    echo "  -o <file>: Output to file"
    exit 1
}

human_readable_size() {
    local size=$1
    local units=("B" "KB" "MB" "GB" "TB")
    local i=0
    while [ "${size}" -ge 1024 ] && [ "$i" -lt 4 ]; do
        size=$((size / 1024))
        i=$((i + 1))
    done
    echo "${size} ${units[$i]}"
}

# --- Argument Parsing ---
while getopts "vro:" opt; do
    case ${opt} in
        v) VERBOSE=true ;; 
        r) RECURSIVE=true ;; 
        o) OUTPUT_FILE="${OPTARG}" ;; 
        \?) usage ;; 
    esac
done
shift $((OPTIND -1))

# --- Argument Validation ---
if [ "$#" -ne 2 ]; then
    usage
fi

LIST_FILE=$1
SEARCH_DIR=$2

if [ ! -f "${LIST_FILE}" ]; then
    echo "Error: List file not found: ${LIST_FILE}" >&2
    exit 1
fi

if [ ! -d "${SEARCH_DIR}" ]; then
    echo "Error: Search directory not found: ${SEARCH_DIR}" >&2
    exit 1
fi

# --- Output Redirection ---
if [ -n "${OUTPUT_FILE}" ]; then
    exec > "${OUTPUT_FILE}"
fi

# --- Main Logic ---
while IFS=, read -r expected_path expected_size; do
    expected_path=$(echo "${expected_path}" | xargs)
    expected_size=$(echo "${expected_size}" | xargs)
    
    found_file=""
    if [ "$RECURSIVE" = true ]; then
        found_file=$(find "${SEARCH_DIR}" -path "*/${expected_path}" 2>/dev/null | head -n 1)
    else
        if [ -f "${SEARCH_DIR}/${expected_path}" ]; then
            found_file="${SEARCH_DIR}/${expected_path}"
        fi
    fi

    if [ -z "${found_file}" ]; then
        echo -e "${expected_path}: ${C_RED}NG(Not Found)${C_RESET}"
        if [ "$VERBOSE" = true ]; then
            echo "  ⇛ Path:          Not Found"
            echo "  ⇛ Last Updated:  Not Found"
            echo "  ⇛ Size:          Not Found"
        fi
    else
        actual_size=$(stat -c%s "${found_file}")
        if [ "${actual_size}" -eq "${expected_size}" ]; then
            echo -e "${expected_path}: ${C_GREEN}OK${C_RESET}"
            if [ "$VERBOSE" = true ]; then
                last_updated=$(date -d @"$(stat -c %Y "${found_file}")" '+%Y-%m-%d %H:%M:%S')
                hr_size=$(human_readable_size ${actual_size})
                echo "  ⇛ Path:          ${found_file}"
                echo "  ⇛ Last Updated:  ${last_updated}"
                echo "  ⇛ Size:          Actual: ${hr_size} (${actual_size} B), Expected: ${hr_size} (${expected_size} B)"
            fi
        else
            echo -e "${expected_path}: ${C_RED}NG(Size Mismatch)${C_RESET}"
            if [ "$VERBOSE" = true ]; then
                last_updated=$(date -d @"$(stat -c %Y "${found_file}")" '+%Y-%m-%d %H:%M:%S')
                hr_actual=$(human_readable_size ${actual_size})
                hr_expected=$(human_readable_size ${expected_size})
                echo "  ⇛ Path:          ${found_file}"
                echo "  ⇛ Last Updated:  ${last_updated}"
                echo "  ⇛ Size:          Actual: ${hr_actual} (${actual_size} B), Expected: ${hr_expected} (${expected_size} B)"
            fi
        fi
    fi
done < "${LIST_FILE}"