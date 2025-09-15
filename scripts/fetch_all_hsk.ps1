# HSK Vocabulary Fetch All Levels Script
# Fetches all HSK levels (1-9) and creates individual + combined CSV files

# Script configuration
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir
$VenvPath = Join-Path $ProjectRoot ".venv"
$DistPath = Join-Path $ProjectRoot "dist"

# Display header
Write-Host "`n================================" -ForegroundColor Cyan
Write-Host "HSK Vocabulary Fetcher" -ForegroundColor Cyan
Write-Host "Fetching All Levels (1-9)" -ForegroundColor Cyan
Write-Host "================================`n" -ForegroundColor Cyan

# Check if virtual environment exists
if (-not (Test-Path $VenvPath)) {
    Write-Host "Virtual environment not found. Creating..." -ForegroundColor Yellow
    Set-Location $ProjectRoot
    python -m venv .venv
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Failed to create virtual environment" -ForegroundColor Red
        exit 1
    }
}

# Activate virtual environment
Write-Host "Activating virtual environment..." -ForegroundColor Yellow
$ActivateScript = Join-Path $VenvPath "Scripts\Activate.ps1"
& $ActivateScript

# Check if dependencies are installed
Write-Host "Checking dependencies..." -ForegroundColor Yellow
python -c "import typer, requests, rich" 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Installing dependencies..." -ForegroundColor Yellow
    pip install -r (Join-Path $ProjectRoot "requirements.txt")
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Failed to install dependencies" -ForegroundColor Red
        exit 1
    }
}

# Create dist directory if it doesn't exist
if (-not (Test-Path $DistPath)) {
    Write-Host "Creating dist directory..." -ForegroundColor Yellow
    New-Item -ItemType Directory -Path $DistPath | Out-Null
}

# Define HSK levels and their corresponding IDs
# Based on the common level IDs from the API
$hskLevels = @(
    @{ Name = "1"; ID = "1"; Description = "HSK 1 (Beginner)" },
    @{ Name = "2"; ID = "2"; Description = "HSK 2 (Elementary)" },
    @{ Name = "3"; ID = "3"; Description = "HSK 3 (Intermediate)" },
    @{ Name = "4"; ID = "4"; Description = "HSK 4 (Upper Intermediate)" },
    @{ Name = "5"; ID = "5"; Description = "HSK 5 (Advanced)" },
    @{ Name = "6"; ID = "6"; Description = "HSK 6 (Proficient)" },
    @{ Name = "7-9"; ID = "12"; Description = "HSK 7-9 (New Advanced)" }
)

# Fetch each HSK level
Write-Host "`nFetching individual HSK levels..." -ForegroundColor Green
$fetchedFiles = @()

foreach ($level in $hskLevels) {
    $outputFile = Join-Path $DistPath "hsk_$($level.Name).csv"
    Write-Host "`n----------------------------------------" -ForegroundColor DarkGray
    Write-Host "Fetching $($level.Description)..." -ForegroundColor Cyan
    Write-Host "Output: $outputFile" -ForegroundColor DarkGray

    # Run the Python script
    Set-Location $ProjectRoot
    $cmd = "python hsk-vocab-getter.py fetch $($level.ID) --output `"$outputFile`" --delay 0.2"
    Write-Host "Command: $cmd" -ForegroundColor DarkGray

    Invoke-Expression $cmd

    if ($LASTEXITCODE -eq 0) {
        Write-Host "Successfully fetched $($level.Description)" -ForegroundColor Green
        $fetchedFiles += $outputFile
    } else {
        Write-Host "Failed to fetch $($level.Description)" -ForegroundColor Red
        Write-Host "Continuing with other levels..." -ForegroundColor Yellow
    }
}

# Concatenate all files into hsk_1-9.csv
Write-Host "`n----------------------------------------" -ForegroundColor DarkGray
Write-Host "Creating combined file hsk_1-9.csv..." -ForegroundColor Cyan

$combinedFile = Join-Path $DistPath "hsk_1-9.csv"
$firstFile = $true
$totalRows = 0

try {
    # Create or clear the combined file
    if (Test-Path $combinedFile) {
        Remove-Item $combinedFile
    }

    foreach ($file in $fetchedFiles) {
        if (Test-Path $file) {
            $content = Get-Content $file -Encoding UTF8
            if ($content.Count -gt 0) {
                if ($firstFile) {
                    # Include header from first file
                    $content | Out-File $combinedFile -Encoding UTF8
                    $firstFile = $false
                    $totalRows += ($content.Count - 1)  # Exclude header in count
                    Write-Host "Added $(Split-Path -Leaf $file) with header ($($content.Count - 1) rows)" -ForegroundColor DarkGray
                } else {
                    # Skip header for subsequent files
                    $content | Select-Object -Skip 1 | Out-File $combinedFile -Encoding UTF8 -Append
                    $rowCount = $content.Count - 1
                    $totalRows += $rowCount
                    Write-Host "Added $(Split-Path -Leaf $file) without header ($rowCount rows)" -ForegroundColor DarkGray
                }
            }
        } else {
            Write-Host "Warning: File not found: $file" -ForegroundColor Yellow
        }
    }

    Write-Host "`nSuccessfully created combined file!" -ForegroundColor Green
    Write-Host "Total vocabulary items: $totalRows" -ForegroundColor Cyan

} catch {
    Write-Host "Error creating combined file: $_" -ForegroundColor Red
    exit 1
}

# Display summary
Write-Host "`n================================" -ForegroundColor Cyan
Write-Host "Summary" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

Write-Host "`nGenerated files in dist/:" -ForegroundColor Green
foreach ($level in $hskLevels) {
    $file = Join-Path $DistPath "hsk_$($level.Name).csv"
    if (Test-Path $file) {
        $lineCount = (Get-Content $file).Count - 1  # Exclude header
        Write-Host "  - hsk_$($level.Name).csv ($lineCount words)" -ForegroundColor White
    }
}

if (Test-Path $combinedFile) {
    Write-Host "  - hsk_1-9.csv ($totalRows words total)" -ForegroundColor Yellow
}

Write-Host "`nThese files are ready to be committed to version control." -ForegroundColor Cyan
Write-Host "Other CSV files in dist/ will remain untracked.`n" -ForegroundColor DarkGray