param(
    [string]$InputDirectory = (Join-Path $PSScriptRoot 'PDF Files'),
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'OCR PDFs')
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command ocrmypdf -ErrorAction SilentlyContinue)) {
    throw 'OCRmyPDF is not available on PATH. See https://ocrmypdf.readthedocs.io/en/latest/installation.html#native-windows'
}
if (-not (Test-Path -LiteralPath $InputDirectory -PathType Container)) {
    throw "Input folder does not exist: $InputDirectory"
}

$inputPath = (Resolve-Path -LiteralPath $InputDirectory).ProviderPath
$pdfs = @(Get-ChildItem -LiteralPath $inputPath -File | Where-Object { $_.Extension -ieq '.pdf' })
if ($pdfs.Count -eq 0) {
    throw "No PDF files found in: $inputPath"
}

if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $OutputDirectory -ErrorAction Stop | Out-Null
}
$outputPath = (Resolve-Path -LiteralPath $OutputDirectory).ProviderPath
if ($inputPath -eq $outputPath) {
    throw 'Input and output folders must be different to protect the original PDFs.'
}

$completed = 0
$skipped = 0
$failed = 0
foreach ($pdf in $pdfs) {
    $destination = Join-Path $outputPath $pdf.Name
    if (Test-Path -LiteralPath $destination) {
        Write-Host "Skipping existing output: $($pdf.Name)"
        $skipped++
        continue
    }

    $temporary = Join-Path $outputPath ('.ocr-' + [guid]::NewGuid().ToString() + '.pdf')
    Write-Host "Processing: $($pdf.Name)"
    try {
        & ocrmypdf --skip-text --output-type pdf --optimize 0 -- $pdf.FullName $temporary
        if ($LASTEXITCODE -ne 0) {
            throw "OCRmyPDF exited with code $LASTEXITCODE."
        }
        Move-Item -LiteralPath $temporary -Destination $destination -ErrorAction Stop
        $completed++
    }
    catch {
        Write-Warning "Failed to process '$($pdf.Name)': $_"
        $failed++
    }
    finally {
        if (Test-Path -LiteralPath $temporary) {
            Remove-Item -LiteralPath $temporary -Force
        }
    }
}

Write-Host "Finished: $completed converted, $skipped skipped, $failed failed."
if ($failed -gt 0) {
    exit 1
}
