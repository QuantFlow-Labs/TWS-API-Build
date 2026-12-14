<#
.SYNOPSIS
  Drops a new IBKR TWS API version into vendor/tws-api/<Version>/ and applies
  the TWS-API-Build overlay (CMake files + platformspecific patch).

.DESCRIPTION
  1. Copies source/, samples/ and API_VersionNum.txt from the extracted IBKR
     package (-DropPath) into vendor/tws-api/<Version>/.
  2. Copies the overlay CMake files from the newest existing version.
  3. Applies patches/<previous-version>/platformspecific.patch when possible
     (falling back to copying the already-patched header from the previous
     version; review with `git diff vendor/tws-api/<Version>` either way).
  4. Detects the protobuf gencode version and proposes the matching vcpkg
     baseline commit. With -UpdatePins it also updates vcpkg.json,
     CMakePresets.json and the default TWSAPI_VERSION in the root CMakeLists.

.EXAMPLE
  .\scripts\new-tws-version.ps1 -Version 1051.00 -DropPath C:\temp\tws-api-1051 -UpdatePins
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Version,
    [Parameter(Mandatory)] [string]$DropPath,
    [switch]$UpdatePins
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
Set-Location $root
$dst = Join-Path $root "vendor\tws-api\$Version"
if (Test-Path $dst) { throw "Destination already exists: $dst (remove it first or choose another version)" }
if (-not (Test-Path "$DropPath\source")) { throw "No source\ folder under -DropPath '$DropPath'" }

$previous = Get-ChildItem 'vendor\tws-api' -Directory | Sort-Object Name | Select-Object -Last 1
if (-not $previous) { throw "No existing vendor version under vendor\tws-api to copy the overlay from" }
Write-Host "Overlay source version: $($previous.Name)"

New-Item -ItemType Directory -Force $dst | Out-Null
foreach ($item in 'source', 'samples', 'API_VersionNum.txt', 'LICENSE', 'NOTICE', 'THIRD_PARTY_LICENSES') {
    if (Test-Path "$DropPath\$item") {
        Copy-Item "$DropPath\$item" "$dst\$item" -Recurse -Force
        Write-Host "copied $item"
    } else {
        Write-Warning "not present in drop (skipped): $item"
    }
}

# Overlay CMake glue from the previous version.
Copy-Item "$($previous.FullName)\CMakeLists.txt" "$dst\CMakeLists.txt" -Force
$clientDst = "$dst\source\cppclient\client"
Copy-Item "$($previous.FullName)\source\cppclient\client\CMakeLists.txt" "$clientDst\CMakeLists.txt" -Force
$sampleDst = "$dst\samples\Cpp\TestCppClient"
if ((Test-Path "$sampleDst") -and (Test-Path "$($previous.FullName)\samples\Cpp\TestCppClient\CMakeLists.txt")) {
    Copy-Item "$($previous.FullName)\samples\Cpp\TestCppClient\CMakeLists.txt" "$sampleDst\CMakeLists.txt" -Force
}
Write-Host "overlay CMake files copied (review: git diff vendor/tws-api/$Version)"

# platformspecific.h patch (IBKR macro -> dllexport/dllimport support).
$patch = Join-Path $root "patches\$($previous.Name)\platformspecific.patch"
$applied = $false
if (Test-Path $patch) {
    Push-Location $dst
    try {
        git apply --check $patch 2>$null
        if ($LASTEXITCODE -eq 0) { git apply $patch; $applied = ($LASTEXITCODE -eq 0) }
    } finally { Pop-Location }
}
if ($applied) {
    Write-Host "platformspecific.patch applied"
} else {
    Write-Warning "patch not applied cleanly - copying patched header from $($previous.Name); REVIEW the diff (IBKR may have changed this file): git diff vendor/tws-api/$Version/source/cppclient/client/platformspecific.h"
    Copy-Item "$($previous.FullName)\source\cppclient\client\platformspecific.h" "$clientDst\platformspecific.h" -Force
}

# Detect protobuf gencode version -> propose vcpkg baseline.
$pbHeader = Get-ChildItem "$clientDst\protobuf\*.pb.h" -ErrorAction SilentlyContinue | Select-Object -First 1
$pbVer = $null
if ($pbHeader) {
    $m = Select-String -Path $pbHeader.FullName -Pattern 'Protobuf C\+\+ Version: ([0-9.]+)' | Select-Object -First 1
    if ($m) { $pbVer = $m.Matches.Groups[1].Value }
}
Write-Host "Detected protobuf gencode version: $pbVer"

$baseline = $null
$vcpkgRoot = $env:VCPKG_ROOT
if (-not $vcpkgRoot -and (Test-Path 'C:\vcpkg')) { $vcpkgRoot = 'C:\vcpkg' }
if ($pbVer -and $vcpkgRoot -and (Test-Path "$vcpkgRoot\.git")) {
    $commits = git -c "safe.directory=$vcpkgRoot" -C $vcpkgRoot log --format='%H' -- ports/protobuf/vcpkg.json
    foreach ($h in $commits) {
        $v = git -c "safe.directory=$vcpkgRoot" -C $vcpkgRoot show "${h}:ports/protobuf/vcpkg.json" 2>$null |
             Select-String '"version":' | Select-Object -First 1
        if ($v -match [regex]::Escape($pbVer)) { $baseline = $h; break }
    }
    if ($baseline) { Write-Host "Matching vcpkg baseline (oldest): $baseline" }
}
if (-not $baseline) {
    Write-Warning "Could not determine a vcpkg baseline for protobuf $pbVer automatically; set builtin-baseline in vcpkg.json manually (see AGENTS.md)."
}

if ($UpdatePins) {
    if ($baseline) {
        (Get-Content 'vcpkg.json' -Raw) -replace '"builtin-baseline":\s*"[0-9a-f]+"', "`"builtin-baseline`": `"$baseline`"" |
            Set-Content 'vcpkg.json' -Encoding ASCII
        Write-Host "vcpkg.json builtin-baseline updated"
    }
    $oldVersion = $previous.Name
    foreach ($file in 'CMakePresets.json', 'CMakeLists.txt') {
        (Get-Content $file -Raw) -replace [regex]::Escape($oldVersion), $Version | Set-Content $file -Encoding UTF8
        Write-Host "$file updated to version $Version (review the diff! root CMakeLists default may need a manual check)"
    }
    Write-Host "NOTE: if the vcpkg baseline changed, delete old build/ trees (vcpkg_installed is per-tree) before reconfiguring."
}

Write-Host "`nNext steps:"
Write-Host "  git diff vendor/tws-api/$Version   # review overlay + patch"
Write-Host "  .\scripts\build-matrix.ps1          # build + verify all toolchains"
