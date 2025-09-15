#!/bin/bash

# HSK Vocabulary Fetch All Levels Script
# Fetches all HSK levels (1-9) and creates individual + combined CSV files

# Script configuration
set -e  # Exit on error
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
VENV_PATH="$PROJECT_ROOT/.venv"
DIST_PATH="$PROJECT_ROOT/dist"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
NC='\033[0m' # No Color

# Display header
echo -e "\n${CYAN}================================${NC}"
echo -e "${CYAN}HSK Vocabulary Fetcher${NC}"
echo -e "${CYAN}Fetching All Levels (1-9)${NC}"
echo -e "${CYAN}================================${NC}\n"

# Check if virtual environment exists
if [ ! -d "$VENV_PATH" ]; then
    echo -e "${YELLOW}Virtual environment not found. Creating...${NC}"
    cd "$PROJECT_ROOT"
    python3 -m venv .venv || python -m venv .venv
    if [ $? -ne 0 ]; then
        echo -e "${RED}Failed to create virtual environment${NC}"
        exit 1
    fi
fi

# Activate virtual environment
echo -e "${YELLOW}Activating virtual environment...${NC}"
source "$VENV_PATH/bin/activate" 2>/dev/null || source "$VENV_PATH/Scripts/activate"

# Check if dependencies are installed
echo -e "${YELLOW}Checking dependencies...${NC}"
python -c "import typer, requests, rich" 2>/dev/null
if [ $? -ne 0 ]; then
    echo -e "${YELLOW}Installing dependencies...${NC}"
    pip install -r "$PROJECT_ROOT/requirements.txt"
    if [ $? -ne 0 ]; then
        echo -e "${RED}Failed to install dependencies${NC}"
        exit 1
    fi
fi

# Create dist directory if it doesn't exist
if [ ! -d "$DIST_PATH" ]; then
    echo -e "${YELLOW}Creating dist directory...${NC}"
    mkdir -p "$DIST_PATH"
fi

# Define HSK levels and their corresponding IDs
declare -a levels=("1" "2" "3" "4" "5" "6" "7-9")
declare -a ids=("1" "2" "3" "4" "5" "6" "12")
declare -a descriptions=(
    "HSK 1 (Beginner)"
    "HSK 2 (Elementary)"
    "HSK 3 (Intermediate)"
    "HSK 4 (Upper Intermediate)"
    "HSK 5 (Advanced)"
    "HSK 6 (Proficient)"
    "HSK 7-9 (New Advanced)"
)

# Array to store fetched files
fetched_files=()

# Fetch each HSK level
echo -e "\n${GREEN}Fetching individual HSK levels...${NC}"

for i in "${!levels[@]}"; do
    level="${levels[$i]}"
    id="${ids[$i]}"
    desc="${descriptions[$i]}"
    output_file="$DIST_PATH/hsk_${level}.csv"

    echo -e "\n${GRAY}----------------------------------------${NC}"
    echo -e "${CYAN}Fetching ${desc}...${NC}"
    echo -e "${GRAY}Output: ${output_file}${NC}"

    # Run the Python script
    cd "$PROJECT_ROOT"
    cmd="python hsk-vocab-getter.py fetch ${id} --output \"${output_file}\" --delay 0.2"
    echo -e "${GRAY}Command: ${cmd}${NC}"

    if eval $cmd; then
        echo -e "${GREEN}Successfully fetched ${desc}${NC}"
        fetched_files+=("$output_file")
    else
        echo -e "${RED}Failed to fetch ${desc}${NC}"
        echo -e "${YELLOW}Continuing with other levels...${NC}"
    fi
done

# Concatenate all files into hsk_1-9.csv
echo -e "\n${GRAY}----------------------------------------${NC}"
echo -e "${CYAN}Creating combined file hsk_1-9.csv...${NC}"

combined_file="$DIST_PATH/hsk_1-9.csv"
first_file=true
total_rows=0

# Remove combined file if it exists
[ -f "$combined_file" ] && rm "$combined_file"

for file in "${fetched_files[@]}"; do
    if [ -f "$file" ]; then
        if [ "$first_file" = true ]; then
            # Include header from first file
            cat "$file" > "$combined_file"
            first_file=false
            row_count=$(($(wc -l < "$file") - 1))
            total_rows=$((total_rows + row_count))
            echo -e "${GRAY}Added $(basename "$file") with header (${row_count} rows)${NC}"
        else
            # Skip header for subsequent files
            tail -n +2 "$file" >> "$combined_file"
            row_count=$(($(wc -l < "$file") - 1))
            total_rows=$((total_rows + row_count))
            echo -e "${GRAY}Added $(basename "$file") without header (${row_count} rows)${NC}"
        fi
    else
        echo -e "${YELLOW}Warning: File not found: ${file}${NC}"
    fi
done

echo -e "\n${GREEN}Successfully created combined file!${NC}"
echo -e "${CYAN}Total vocabulary items: ${total_rows}${NC}"

# Display summary
echo -e "\n${CYAN}================================${NC}"
echo -e "${CYAN}Summary${NC}"
echo -e "${CYAN}================================${NC}"

echo -e "\n${GREEN}Generated files in dist/:${NC}"
for i in "${!levels[@]}"; do
    level="${levels[$i]}"
    file="$DIST_PATH/hsk_${level}.csv"
    if [ -f "$file" ]; then
        line_count=$(($(wc -l < "$file") - 1))
        echo -e "  - hsk_${level}.csv (${line_count} words)"
    fi
done

if [ -f "$combined_file" ]; then
    echo -e "${YELLOW}  - hsk_1-9.csv (${total_rows} words total)${NC}"
fi

echo -e "\n${CYAN}These files are ready to be committed to version control.${NC}"
echo -e "${GRAY}Other CSV files in dist/ will remain untracked.${NC}\n"