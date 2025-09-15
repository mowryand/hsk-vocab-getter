"""
HSK Vocabulary Fetcher - Download HSK words from api.hskmock.com to CSV

This tool fetches Chinese HSK vocabulary data and exports it to CSV format.
Supports filtering by level, keyword, and initial character.
"""

import csv
import time
from pathlib import Path
from typing import Any, Dict, Iterable, List

import requests
import typer
from requests.adapters import HTTPAdapter
from rich.console import Console
from rich.table import Table
from typing_extensions import Annotated
from urllib3.util.retry import Retry

app = typer.Typer(
    help="HSK Vocabulary Fetcher - Download HSK words from api.hskmock.com",
    add_completion=False,
)
console = Console()

API_URL = "https://api.hskmock.com/mock/word/searchWords"


def make_session() -> requests.Session:
    """Create HTTP session with retry logic and proper headers."""
    s = requests.Session()
    retry = Retry(
        total=5,
        backoff_factor=0.3,
        status_forcelist=(429, 500, 502, 503, 504),
        allowed_methods=frozenset(["POST"]),
    )
    s.mount("https://", HTTPAdapter(max_retries=retry))
    s.headers.update({
        "Accept": "application/json, text/plain, */*",
        "Content-Type": "application/json",
        "Origin": "https://www.chinesetest.cn",
        "Referer": "https://www.chinesetest.cn/",
        "User-Agent": "Mozilla/5.0 (compatible; HSKFetcher/1.0)",
    })
    return s


def flatten(d: Dict[str, Any], prefix: str = "") -> Dict[str, Any]:
    """Flatten nested dictionaries into dot-notation keys."""
    out = {}
    for k, v in d.items():
        key = f"{prefix}.{k}" if prefix else k
        if isinstance(v, dict):
            out.update(flatten(v, key))
        else:
            out[key] = v
    return out


def extract_items(payload: Any) -> List[Dict[str, Any]]:
    """
    Extract list items from various API response formats.

    Handles common patterns like:
    - {"data": {"list": [...]}}
    - {"data": {"records": [...]}}
    - {"data": [...]}
    - {"list": [...]}
    - [...]
    """
    obj = payload
    if isinstance(obj, dict) and "data" in obj:
        obj = obj["data"]
    if isinstance(obj, dict):
        for key in ("list", "records", "rows", "items"):
            if key in obj and isinstance(obj[key], list):
                return obj[key]
        # Fall back: first list-of-dicts value
        for v in obj.values():
            if isinstance(v, list) and (not v or isinstance(v[0], dict)):
                return v
        return []
    if isinstance(obj, list):
        return obj
    return []


def fetch_all(
    level_ids: List[int],
    initial: str,
    keyword: str,
    page_size: int,
    delay: float,
    show_progress: bool = True,
) -> List[Dict[str, Any]]:
    """Fetch all pages of HSK vocabulary data."""
    sess = make_session()
    page_num = 1
    rows: List[Dict[str, Any]] = []

    # Simple progress without spinner to avoid Windows encoding issues
    if show_progress:
        console.print("[cyan]Fetching HSK vocabulary...[/cyan]")

    while True:
        body = {
            "level_ids": level_ids,
            "initial": initial,
            "keyword": keyword,
            "page_num": page_num,
            "page_size": page_size,
        }

        if show_progress:
            console.print(f"[dim]Fetching page {page_num}...[/dim]")

        try:
            r = sess.post(API_URL, json=body, timeout=20)
            r.raise_for_status()
        except requests.RequestException as e:
            console.print(f"[red]Error fetching page {page_num}: {e}[/red]")
            break

        items = extract_items(r.json())
        if not items:
            break

        rows.extend(items)
        if show_progress:
            console.print(f"[green]Fetched {len(rows)} items (page {page_num})[/green]")

        if len(items) < page_size:
            break

        page_num += 1
        if delay:
            time.sleep(delay)

    return rows


def clean_data(rows: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """Clean and simplify vocabulary data.

    - Removes unnecessary columns (full_translation, is_peg, tts_url)
    - Simplifies levels field to extract just the HSK level string
    """
    cleaned = []
    for row in rows:
        # Create cleaned row
        clean_row = {}
        for k, v in row.items():
            # Skip unwanted columns
            if k in ('full_translation', 'is_peg', 'tts_url'):
                continue
            # Simplify levels field
            elif k == 'levels' and isinstance(v, dict):
                # Extract level_name (e.g., "HSK7-9") from the dict
                clean_row['level'] = v.get('level_name', '')
            elif k == 'levels' and isinstance(v, list) and v:
                # Handle list of level dicts
                if isinstance(v[0], dict):
                    clean_row['level'] = v[0].get('level_name', '')
                else:
                    clean_row['level'] = str(v[0])
            elif k != 'levels':  # Keep all other fields except raw levels
                clean_row[k] = v
        cleaned.append(clean_row)
    return cleaned


def choose_columns(items: Iterable[Dict[str, Any]]) -> List[str]:
    """Select and order columns for CSV output."""
    # Known preferred columns first if present; then the rest sorted
    preferred = [
        "word", "hanzi", "simplified", "traditional",
        "pinyin", "pinyin_num", "meaning", "translation", "definitions",
        "pos", "level", "level_id", "level_name", "band",
    ]
    keys = set()
    for it in items:
        keys.update(flatten(it).keys())
    ordered = [k for k in preferred if k in keys]
    ordered += sorted(k for k in keys if k not in ordered)
    return ordered


@app.command(name="fetch")
def fetch(
    levels: Annotated[
        str,
        typer.Argument(
            help="HSK level IDs (comma-separated, e.g., '12' or '12,13')",
            metavar="LEVELS",
        ),
    ],
    output: Annotated[
        Path,
        typer.Option(
            "--output",
            "-o",
            help="Output CSV file path",
            dir_okay=False,
            writable=True,
        ),
    ] = Path("dist/hsk_words.csv"),
    keyword: Annotated[
        str,
        typer.Option(
            "--keyword",
            "-k",
            help="Filter by keyword (e.g., '水' for water-related words)",
        ),
    ] = "",
    initial: Annotated[
        str,
        typer.Option(
            "--initial",
            "-i",
            help="Filter by initial character",
        ),
    ] = "",
    page_size: Annotated[
        int,
        typer.Option(
            "--page-size",
            "-p",
            help="Number of items per API request",
            min=1,
            max=1000,
        ),
    ] = 200,
    delay: Annotated[
        float,
        typer.Option(
            "--delay",
            "-d",
            help="Delay between API requests in seconds",
            min=0.0,
            max=10.0,
        ),
    ] = 0.15,
    quiet: Annotated[
        bool,
        typer.Option(
            "--quiet",
            "-q",
            help="Suppress progress output",
        ),
    ] = False,
    clean: Annotated[
        bool,
        typer.Option(
            "--clean/--no-clean",
            help="Clean up the output by removing unnecessary columns and simplifying data",
        ),
    ] = True,
) -> None:
    """
    Fetch HSK vocabulary from api.hskmock.com and save to CSV.

    Examples:

        # Fetch HSK level 12 vocabulary
        python hsk-vocab-getter.py 12

        # Fetch multiple levels to custom output
        python hsk-vocab-getter.py 12,13 --output hsk_intermediate.csv

        # Search for water-related words in level 12
        python hsk-vocab-getter.py 12 --keyword 水 --output water_words.csv
    """
    # Parse level IDs
    try:
        level_ids = [int(x.strip()) for x in levels.split(",") if x.strip()]
    except ValueError:
        console.print(
            "[red]Error: Levels must be comma-separated integers (e.g., 12 or 12,13)[/red]"
        )
        raise typer.Exit(2)

    if not level_ids:
        console.print("[red]Error: At least one level ID is required[/red]")
        raise typer.Exit(2)

    # Display fetch parameters
    if not quiet:
        table = Table(title="Fetch Parameters", show_header=False)
        table.add_column("Parameter", style="cyan")
        table.add_column("Value", style="yellow")
        table.add_row("Levels", ", ".join(str(level_id) for level_id in level_ids))
        table.add_row("Output", str(output))
        if keyword:
            table.add_row("Keyword", keyword)
        if initial:
            table.add_row("Initial", initial)
        table.add_row("Page Size", str(page_size))
        table.add_row("Delay", f"{delay}s")
        console.print(table)
        console.print()

    # Fetch data
    rows = fetch_all(
        level_ids=level_ids,
        initial=initial,
        keyword=keyword,
        page_size=page_size,
        delay=delay,
        show_progress=not quiet,
    )

    if not rows:
        console.print(
            "[yellow]No rows returned. Try different level IDs or filters.[/yellow]"
        )
        raise typer.Exit(1)

    # Clean data if requested
    if clean:
        if not quiet:
            console.print("[dim]Cleaning up data...[/dim]")
        rows = clean_data(rows)

    # Prepare and write CSV
    flat_rows = [flatten(r) for r in rows]
    cols = choose_columns(flat_rows)

    # Ensure output directory exists
    output.parent.mkdir(parents=True, exist_ok=True)

    with open(output, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        for r in flat_rows:
            # Ensure all values are stringifiable and no lists sneak in
            safe = {}
            for k, v in r.items():
                if isinstance(v, list):
                    # Convert list items to strings first, handling dicts/objects
                    str_items = [str(item) for item in v]
                    safe[k] = ",".join(str_items)
                else:
                    safe[k] = v
            w.writerow(safe)

    # Success message
    if not quiet:
        console.print(
            f"[green]Success! Wrote {len(rows)} rows to {output}[/green]"
        )

        # Skip sample display to avoid encoding issues with Chinese characters
        console.print(f"[dim]Data successfully saved. Check {output} for details.[/dim]")


@app.command()
def list_levels() -> None:
    """
    List common HSK level IDs and their descriptions.

    This is a helper command to show which level IDs are typically available.
    """
    table = Table(title="Common HSK Level IDs")
    table.add_column("Level ID", style="cyan", justify="center")
    table.add_column("Description", style="yellow")
    table.add_column("Approximate Word Count", justify="right")

    # Valid HSK level IDs for the API
    levels = [
        ("1", "HSK 1 (Beginner)", "150"),
        ("2", "HSK 2 (Elementary)", "150"),
        ("3", "HSK 3 (Intermediate)", "300"),
        ("4", "HSK 4 (Upper Intermediate)", "600"),
        ("5", "HSK 5 (Advanced)", "1300"),
        ("6", "HSK 6 (Proficient)", "2500"),
        ("12", "HSK 7-9 (New Advanced)", "3907"),
    ]

    for level_id, desc, count in levels:
        table.add_row(level_id, desc, count)

    console.print(table)
    console.print(
        "\n[dim]Note: These are the valid level IDs for the API. Level 12 represents HSK 7-9 combined.[/dim]"
    )


@app.command()
def version() -> None:
    """Show version information."""
    console.print("[cyan]HSK Vocabulary Fetcher[/cyan] v1.0.0")
    console.print("Fetch HSK vocabulary from api.hskmock.com")


if __name__ == "__main__":
    app()