# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a Python script for fetching HSK (Hanyu Shuiping Kaoshi/Chinese Proficiency Test) vocabulary data from the api.hskmock.com API and exporting it to CSV format.

## Commands

### Setup and Installation

```bash
# Create virtual environment
python -m venv .venv

# Activate virtual environment (Windows PowerShell)
.\.venv\Scripts\Activate.ps1

# Activate virtual environment (Unix/Linux/macOS)
source .venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Install development dependencies
pip install -r requirements-dev.txt
```

### Running the Script

This project uses direct Python invocation (with Typer CLI):

```bash
# Basic usage - fetch HSK level 3 vocabulary (positional argument)
python hsk-vocab-getter.py fetch 3

# Fetch multiple levels to custom output (HSK 7-9 uses level ID 12)
python hsk-vocab-getter.py fetch 1,2,3 --output hsk_intermediate.csv

# Search for water-related words (short options available)
python hsk-vocab-getter.py fetch 1,2,3 -k 水 -o water_words.csv

# Adjust settings with long options
python hsk-vocab-getter.py fetch 4 --page-size 100 --delay 0.3 --quiet

# Get help on available commands
python hsk-vocab-getter.py --help

# List common HSK level IDs (Valid IDs: 1,2,3,4,5,6,12 where 12=HSK 7-9)
python hsk-vocab-getter.py list-levels

# Show version
python hsk-vocab-getter.py version
```

## Architecture

The script is a single-file Python application using Typer for CLI that:

1. **Makes paginated API requests** to `https://api.hskmock.com/mock/word/searchWords` with retry logic and session management
2. **Handles various response formats** by attempting to extract items from common JSON structures (data.list, data.records, etc.)
3. **Flattens nested JSON** structures into CSV-friendly format using dot notation (e.g., `parent.child`)
4. **Auto-selects columns** with preferred ordering for common HSK vocabulary fields (word, pinyin, meaning, level, etc.)
5. **Provides rich CLI experience** with progress bars, colored output, and formatted tables using Typer and Rich libraries

Key functions:
- `make_session()`: Creates HTTP session with retry logic and proper headers
- `fetch_all()`: Handles pagination to retrieve all matching vocabulary items
- `extract_items()`: Flexibly extracts list data from various API response shapes
- `flatten()`: Converts nested dictionaries to flat key-value pairs
- `choose_columns()`: Determines CSV column order with preferred fields first

## Project Structure

```
hsk-vocab-getter/
├── hsk-vocab-getter.py      # Main script
├── requirements.txt         # Production dependencies
├── requirements-dev.txt     # Development dependencies
├── .gitignore               # Git ignore rules
├── CLAUDE.md                # This file
├── scripts/                 # Convenience runner scripts
│   ├── fetch_all_hsk.ps1   # PowerShell script to fetch all HSK levels
│   └── fetch_all_hsk.sh    # Bash script to fetch all HSK levels
├── dist/                    # Output directory for CSV files
│   └── .gitkeep
└── .venv/                   # Virtual environment (git-ignored)
```

## API Details

The script interacts with the HSK Mock API using POST requests with the following payload structure:
- `level_ids`: List of integer level IDs (Valid values: 1,2,3,4,5,6,12 where 12 represents HSK 7-9)
- `keyword`: Optional search filter
- `initial`: Optional initial character filter
- `page_num`: Current page number for pagination
- `page_size`: Number of items per page (default 200)