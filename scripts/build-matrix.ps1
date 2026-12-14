<#
.SYNOPSIS
  Builds the full toolchain x linkage matrix (MSVC + MinGW on Windows),
  installs each variant into dist/, copies the vcpkg payload alongside, and
  verifies both examples (consumer-test, bid-test) against every install.
.PARAMETER Toolchains
  Defaults to @('msvc','mingw').
.PARAMETER Linkages
  Defaults to @('shared','static').
.PARAMETER SkipConsumer
  Only build/install the libraries; skip the consumer verification runs.
.EXAMPLE
  .\scripts\build-matrix.ps1
  .\scripts\build-matrix.ps1 -Toolchains msvc -Linkages shared
#>
[CmdletBinding()]
param(
    [string[]]$Toolchains = @('msvc', 'mingw'),
    [string[]]$Linkages = @('shared', 'static'),
    [switch]$SkipConsumer
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
Set-Location $root

$VS_CMAKE = 'C:\Program Files\Microsoft Visual Studio\18\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
$cmake = if (Test-Path $VS_CMAKE) { $VS_CMAKE } else { 'cmake' }
$MINGW_BIN = if (Test-Path 'C:\msys64\ucrt64\bin\gcc.exe') { 'C:\msys64\ucrt64\bin' } else { 'C:\Qt\Tools\llvm-mingw1706_64\bin' }

$version = (Get-ChildItem 'vendor\tws-api' -Directory | Sort-Object Name | Select-Object -Last 1).Name
if (-not $version) { throw "No vendor drop found under vendor\tws-api" }
Write-Host "TWS API version: $version"

$triplets = @{
    'msvc-shared' = 'x64-windows'
    'msvc-static' = 'x64-windows-static-md'
    'mingw-shared' = 'x64-mingw-dynamic'
    'mingw-static' = 'x64-mingw-static'
}

function Invoke-Checked([string]$Step, [scriptblock]$Block) {
    Write-Host "`n=== $Step ===" -ForegroundColor Cyan
    # Native stderr (compiler diagnostics) must not terminate the script
    # halfway through a line on Windows PowerShell; check exit code instead.
    $prevEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $Block } finally { $ErrorActionPreference = $prevEAP }
    if ($LASTEXITCODE -ne 0) { throw "$Step failed with exit code $LASTEXITCODE" }
}

function Copy-Payload([string]$Preset, [string]$Dst) {
    $triplet = $triplets[$Preset]
    $src = Join-Path $root "build\$Preset\vcpkg_installed\$triplet"
    if (-not (Test-Path $src)) { throw "vcpkg payload not found: $src" }
    Write-Host "Copying vcpkg payload ($triplet) -> $Dst"
    if (Test-Path "$src\bin") { Copy-Item "$src\bin\*" "$Dst\bin" -Force -ErrorAction SilentlyContinue }
    Copy-Item "$src\lib\*" "$Dst\lib" -Force
    robocopy "$src\include" "$Dst\include" /E /NJH /NJS | Out-Null
    if ($LASTEXITCODE -gt 7) { throw "robocopy include failed ($LASTEXITCODE)" }
    foreach ($d in 'share', 'debug', 'tools') {
        if (Test-Path "$src\$d") {
            robocopy "$src\$d" "$Dst\$d" /E /NJH /NJS | Out-Null
            if ($LASTEXITCODE -gt 7) { throw "robocopy $d failed ($LASTEXITCODE)" }
        }
    }
}

$results = @()
foreach ($tc in $Toolchains) {
    if ($tc -eq 'mingw' -and (Test-Path $MINGW_BIN)) {
        # vcpkg's compiler detection inherits PATH only.
        $env:PATH = "$MINGW_BIN;$env:PATH"
    }
    foreach ($link in $Linkages) {
        $preset = "$tc-$link"
        $dst = Join-Path $root "dist\$tc\x64\$link\$version"
        $ok = $true
        try {
            Invoke-Checked "configure $preset" { & $cmake --preset $preset }
            Invoke-Checked "build $preset" { & $cmake --build --preset $preset --parallel }
            if ($tc -eq 'msvc') {
                Invoke-Checked "install $preset" { & $cmake --install "build\$preset" --config Release }
            } else {
                Invoke-Checked "install $preset" { & $cmake --install "build\$preset" }
            }
            Copy-Payload $preset $dst

            if (-not $SkipConsumer) {
                $consArgs = @('-DCMAKE_PREFIX_PATH=' + $dst)
                if ($tc -eq 'msvc') {
                    $consGen = @('-G', 'Visual Studio 18 2026', '-A', 'x64')
                } else {
                    $consGen = @('-G', 'MinGW Makefiles', '-DCMAKE_TOOLCHAIN_FILE=' + (Join-Path $root 'cmake\toolchains\mingw64.cmake'), '-DCMAKE_BUILD_TYPE=Release')
                }
                foreach ($example in 'consumer-test', 'bid-test') {
                    $bdir = Join-Path $root "build\verify-$preset-$example"
                    Invoke-Checked "consumer configure $example ($preset)" {
                        & $cmake -S "examples\$example" -B $bdir @consGen @consArgs
                    }
                    Invoke-Checked "consumer build $example ($preset)" {
                        & $cmake --build $bdir --config Release --parallel
                    }
                    $exe = if ($tc -eq 'msvc') { "$bdir\Release\$example.exe" } else { "$bdir\$example.exe" }
                    $oldPath = $env:PATH
                    try {
                        $extra = @()
                        if ($link -eq 'shared') { $extra += "$dst\bin" }
                        if ($tc -eq 'mingw') { $extra += $MINGW_BIN }
                        if ($extra.Count) { $env:PATH = ($extra -join ';') + ';' + $oldPath }
                        Invoke-Checked "consumer run $example ($preset)" { & $exe }
                    } finally { $env:PATH = $oldPath }
                }
            }
        }
        catch {
            $ok = $false
            Write-Host "FAILED $preset : $_" -ForegroundColor Red
        }
        $results += [pscustomobject]@{ Preset = $preset; OK = $ok }
    }
}

Write-Host "`n=== SUMMARY ===" -ForegroundColor Cyan
$results | Format-Table -AutoSize | Out-String | Write-Host
if ($results.OK -contains $false) { exit 1 }
Write-Host "ALL PASS"
