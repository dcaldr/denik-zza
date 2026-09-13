<#
.SYNOPSIS
    Sestaví aplikaci Deník ZZA pro Windows a vytvoří instalační balíček přes Inno Setup.
.DESCRIPTION
    1. Načte verzi z pubspec.yaml
    2. Provede flutter build windows --release
    3. Detekuje Inno Setup kompilátor (ISCC.exe)
    4. Zkompiluje instalátor do složky build/installer/
    5. Vypočítá SHA256 hash pro GitHub Releases / WinGet
#>

$ErrorActionPreference = "Stop"

$ProjectRoot = Resolve-Path "$PSScriptRoot\.."
Set-Location $ProjectRoot

# Načtení verze z pubspec.yaml (odstraníme případný +build suffix pro název instalátoru)
$pubspecPath = Join-Path $ProjectRoot "pubspec.yaml"
$pubspecContent = Get-Content $pubspecPath -Raw
if ($pubspecContent -match 'version:\s*([^\r\n+]+)') {
    $AppVersion = $Matches[1].Trim()
} else {
    $AppVersion = "1.0.0"
}
Write-Host "Verze aplikace: $AppVersion" -ForegroundColor Yellow

Write-Host "=== 1. Sestavuji Flutter Windows Release ===" -ForegroundColor Cyan
flutter build windows --release
if ($LASTEXITCODE -ne 0) {
    Write-Error "Flutter build windows selhal."
    exit $LASTEXITCODE
}

Write-Host "=== 2. Hledám Inno Setup kompilátor (ISCC.exe) ===" -ForegroundColor Cyan
$isccCmd = Get-Command iscc -ErrorAction SilentlyContinue
$isccPath = $null
if ($isccCmd) {
    $isccPath = $isccCmd.Source
}

if (-not $isccPath) {
    $possiblePaths = @(
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles}\Inno Setup 6\ISCC.exe"
    )
    foreach ($path in $possiblePaths) {
        if (Test-Path $path) {
            $isccPath = $path
            break
        }
    }
}

if (-not $isccPath) {
    Write-Warning "Inno Setup nebyl nalezen!"
    Write-Host "Nainstalujte jej prosím jedním příkazem:" -ForegroundColor Yellow
    Write-Host "  winget install JRSoftware.InnoSetup" -ForegroundColor Green
    exit 1
}

Write-Host "Používám ISCC: $isccPath" -ForegroundColor Green

Write-Host "=== 3. Vytvářím instalační balíček pro verzi $AppVersion ===" -ForegroundColor Cyan
$issFile = Join-Path $ProjectRoot "windows\installer\inno_setup.iss"

& $isccPath "/DMyAppVersion=$AppVersion" $issFile
if ($LASTEXITCODE -ne 0) {
    Write-Error "Chyba při kompilaci instalátoru přes Inno Setup."
    exit $LASTEXITCODE
}

Write-Host "=== 4. Hotovo! Kontrola výstupu a hash ===" -ForegroundColor Cyan
$installerFolder = Join-Path $ProjectRoot "build\installer"
$installerFiles = Get-ChildItem -Path $installerFolder -Filter "DenikZZA_Setup_v*.exe" | Sort-Object LastWriteTime -Descending

if ($installerFiles.Count -gt 0) {
    $latestInstaller = $installerFiles[0]
    $hash = (Get-FileHash -Path $latestInstaller.FullName -Algorithm SHA256).Hash

    Write-Host ""
    Write-Host "Instalátor úspěšně vytvořen:" -ForegroundColor Green
    Write-Host "  Soubor:   $($latestInstaller.FullName)" -ForegroundColor White
    Write-Host "  Velikost: $([math]::Round($latestInstaller.Length / 1MB, 2)) MB" -ForegroundColor White
    Write-Host "  SHA256:   $hash" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Pro WinGet manifest / GitHub Releases použijte hash výše." -ForegroundColor Cyan
} else {
    Write-Warning "Instalátor nebyl v adresáři build\installer nalezen."
}
