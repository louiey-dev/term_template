param (
    [string]$Version = "",
    [string]$AppName = "",
    [switch]$SkipFlutterBuild
)

$ErrorActionPreference = "Stop"

# Navigate to project root directory
$ProjectRoot = (Get-Item $PSScriptRoot).Parent.FullName
Set-Location $ProjectRoot

# 1. Read project name and version from pubspec.yaml
$ProjName = ""
$pubspecPath = Join-Path $ProjectRoot "pubspec.yaml"
if (Test-Path $pubspecPath) {
    $pubspec = Get-Content $pubspecPath -Raw
    if ($pubspec -match "(?m)^name:\s*([A-Za-z0-9_.-]+)") {
        $ProjName = $matches[1].Trim()
    }
    if (-not $Version -and $pubspec -match "(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)") {
        $Version = $matches[1].Trim()
    }
}
if (-not $ProjName) {
    $ProjName = Split-Path $ProjectRoot -Leaf
}
if (-not $Version) {
    $Version = "0.1.0"
}

# 2. Determine display AppName (from app_info_provider.dart if not provided)
if (-not $AppName) {
    $appInfoPath = Join-Path $ProjectRoot "lib\core\app_info_provider.dart"
    if (Test-Path $appInfoPath) {
        $appInfo = Get-Content $appInfoPath -Raw
        if ($appInfo -match "const\s+kAppName\s*=\s*['""]([^'""]+)['""]") {
            $AppName = $matches[1].Trim()
        }
    }
}
if (-not $AppName) {
    $AppName = $ProjName
}

# 3. Determine Windows executable name (from windows\CMakeLists.txt)
$BinaryName = $ProjName
$cmakePath = Join-Path $ProjectRoot "windows\CMakeLists.txt"
if (Test-Path $cmakePath) {
    $cmakeContent = Get-Content $cmakePath -Raw
    if ($cmakeContent -match 'set\s*\(\s*BINARY_NAME\s+"([^"]+)"\s*\)') {
        $BinaryName = $matches[1].Trim()
    }
}
$AppExeName = "$BinaryName.exe"
$OutputBaseFilename = "${ProjName}_Setup_v${Version}"

Write-Host "=== Building $AppName Windows Release & Installer ===" -ForegroundColor Cyan
Write-Host "Project Name: $ProjName" -ForegroundColor Yellow
Write-Host "App Name:     $AppName" -ForegroundColor Yellow
Write-Host "Executable:   $AppExeName" -ForegroundColor Yellow
Write-Host "App Version:  $Version" -ForegroundColor Yellow

# 4. Build Flutter Windows Release
if (-not $SkipFlutterBuild) {
    Write-Host "`n[Step 1/3] Running flutter build windows --release..." -ForegroundColor Green
    flutter build windows --release
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Flutter build failed with exit code $LASTEXITCODE"
        exit $LASTEXITCODE
    }
} else {
    Write-Host "`n[Step 1/3] Skipping Flutter build (-SkipFlutterBuild)." -ForegroundColor Gray
}

# 5. Locate Inno Setup Compiler (ISCC.exe)
Write-Host "`n[Step 2/3] Locating Inno Setup Compiler (ISCC.exe)..." -ForegroundColor Green
$isccPath = $null

# Check PATH
$isccCmd = Get-Command iscc.exe -ErrorAction SilentlyContinue
if ($isccCmd) {
    $isccPath = $isccCmd.Source
}

# Check common install locations
if (-not $isccPath) {
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
        "$env:LOCALAPPDATA\Programs\Inno Setup 7\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 7\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 7\ISCC.exe"
    )
    foreach ($cand in $candidates) {
        if (Test-Path $cand) {
            $isccPath = $cand
            break
        }
    }
}

if (-not $isccPath) {
    Write-Error "Inno Setup Compiler (ISCC.exe) not found. Please install Inno Setup 6 (e.g. run: winget install JRSoftware.InnoSetup -e)"
    exit 1
}

Write-Host "Found ISCC at: $isccPath" -ForegroundColor Gray

# 6. Compile Installer (output placed in installer\)
Write-Host "`n[Step 3/3] Compiling Installer executable..." -ForegroundColor Green
$issFile = Join-Path $PSScriptRoot "app_setup.iss"

& "$isccPath" `
    "/DMyAppName=$AppName" `
    "/DMyAppVersion=$Version" `
    "/DMyAppExeName=$AppExeName" `
    "/DMyAppOutputBaseFilename=$OutputBaseFilename" `
    "$issFile"
if ($LASTEXITCODE -ne 0) {
    Write-Error "Inno Setup compilation failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

$outputExe = Join-Path $PSScriptRoot "$OutputBaseFilename.exe"
if (Test-Path $outputExe) {
    $fileItem = Get-Item $outputExe
    $sizeMB = [math]::Round($fileItem.Length / 1MB, 2)
    Write-Host "`n========================================================" -ForegroundColor Cyan
    Write-Host " SUCCESS! Windows Installer Created Successfully." -ForegroundColor Green
    Write-Host " Output file: $outputExe" -ForegroundColor Yellow
    Write-Host " File size:   $sizeMB MB" -ForegroundColor Yellow
    Write-Host "========================================================" -ForegroundColor Cyan
} else {
    Write-Host "`nInstaller compilation completed in $PSScriptRoot." -ForegroundColor Green
}
