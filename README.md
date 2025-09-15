# HSK Vocabulary Getter

Download Chinese HSK vocabulary from api.hskmock.com to CSV format.

This runs off the same API that powers the official [www.chinesetest.cn](https://www.chinesetest.cn/HSK/3) website.

The results agree with the [official Chinese MOE PDF](http://www.moe.gov.cn/jyb_xwfb/gzdt_gzdt/s5987/202103/W020210329527301787356.pdf).


## Quick Start

```bash
# Install
python -m venv .venv
.\.venv\Scripts\activate  # Windows
source .venv/bin/activate  # Unix/Linux
pip install -r requirements.txt

# List available HSK levels
python hsk-vocab-getter.py list-levels

# Fetch HSK level 3 vocabulary
python hsk-vocab-getter.py fetch 3

# Fetch multiple levels with keyword filter
python hsk-vocab-getter.py fetch 1,2,3 -k 水 -o dist/water_words.csv
```


## Features

- 🔄 Automatic pagination for large datasets
- 🔍 Filter by keyword or initial character
- 📊 Rich CLI with progress bars and formatted output
- 🛡️ Retry logic for API resilience
- 📁 Auto-flattens nested JSON to CSV


## Help

```bash
python hsk-vocab-getter.py --help
```