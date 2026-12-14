<#
.SYNOPSIS
  Renames the real project directory (default: ...\Projects\TWS-API-Build)
  so the project is one self-contained folder with the agreed name.

.DESCRIPTION
  Run this on the HOST machine in a normal PowerShell (not inside an agent
  sandbox terminal), after closing Visual Studio and OpenCode.

  Two host layouts are handled:
   1. Real directory (the normal case on the host):
      D:\Users\andre\Projects\TWS API 1050.02 is a real folder. It is
      renamed in place to ...\Projects\TWS-API-Build.
   2. Junction layout (if the Projects paths are junctions whose targets
      exist): the target folder is moved to the destination and the old
      junction links are removed.

  Safety: inside an agent sandbox the junction targets are not visible
  (the sandbox mounts the workspace differently). In that case the script
  aborts WITHOUT changing anything - run it on the host instead.

.EXAMPLE
  .\scripts\rename-project.ps1 -WhatIf
  .\scripts\rename-project.ps1
  .\scripts\rename-project.ps1 -Destination D:\Users\andre\Projects\TWS-API-Build -KeepMirrorJunction
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Destination = 'D:\Users\andre\Projects\TWS-API-Build',
    [switch]$KeepMirrorJunction
)

$ErrorActionPreference = 'Stop'

$candidates = @(
    'D:\Users\andre\Projects\TWS API 1050.02',
    (Get-Location).Path,
    'C:\Users\Opencode\Projects\TWS API 1050.02'
) | Select-Object -Unique

$realDirs = @()
$junctions = @()
$invisibleTargets = @()
foreach ($path in $candidates) {
    if (-not (Test-Path $path)) { continue }
    $item = Get-Item $path -Force
    $target = @($item.Target)[0]
    if ($target -and (Test-Path $target)) {
        $junctions += [pscustomobject]@{ Path = $path; Target = $target }
    } elseif ($target) {
        # Junction-like entry whose target is not visible (agent sandbox).
        $invisibleTargets += $target
    } else {
        # No target: a real directory (normal host layout).
        $realDirs += $path
    }
}

if ($realDirs.Count -eq 0 -and $junctions.Count -eq 0) {
    Write-Error @"
No real project directory found, and junction target(s) are not visible from here:
$($invisibleTargets -join ', ')
This is expected inside an agent sandbox. Run this script on the host in a
normal PowerShell (close Visual Studio and OpenCode first), from:
  cd "D:\Users\andre\Projects\TWS API 1050.02"
Nothing was changed.
"@
}

# --- Case 1: real directory (normal host layout) ---------------------------
if ($realDirs.Count -gt 0) {
    $source = @($realDirs | Where-Object { $_ -like '*andre*' }) | Select-Object -First 1
    if (-not $source) { $source = $realDirs[0] }
    if ($source -eq $Destination) {
        Write-Host "Already renamed: $source"
        return
    }
    if (Test-Path $Destination) {
        throw "Destination already exists: $Destination - remove it or choose another -Destination."
    }
    if ($PSCmdlet.ShouldProcess("$source -> $Destination", 'Rename real project directory')) {
        Move-Item $source $Destination
        Write-Host "renamed: $source -> $Destination"
    }
    if ($realDirs.Count -gt 1) {
        Write-Warning "Other candidate directories also exist (check manually): $($realDirs -join ', ')"
    }
    Write-Host "`nDone. Reopen OpenCode from $Destination, then run 'git status' and rebuild one variant:"
    Write-Host "  .\scripts\build-matrix.ps1 -Toolchains msvc -Linkages shared"
    return
}

# --- Case 2: visible junction targets --------------------------------------
$targets = @($junctions | ForEach-Object Target | Select-Object -Unique)
Write-Host "Junctions:"
$junctions | Format-Table -AutoSize | Out-String | Write-Host
if (Test-Path $Destination) {
    throw "Destination already exists: $Destination"
}
$moved = $false
foreach ($target in $targets) {
    if ($moved) { Write-Host "skipping (same underlying folder?): $target"; continue }
    if ($PSCmdlet.ShouldProcess("$target -> $Destination", 'Move real project folder')) {
        Move-Item $target $Destination
        Write-Host "moved: $target -> $Destination"
        $moved = $true
    }
}
foreach ($j in $junctions) {
    if ((Test-Path $j.Path) -and $PSCmdlet.ShouldProcess($j.Path, 'Remove junction link')) {
        cmd /c rmdir "$($j.Path)"
        Write-Host "junction removed: $($j.Path)"
    }
}
if ($KeepMirrorJunction) {
    $mirror = 'C:\Users\Opencode\Projects\TWS-API-Build'
    if (-not (Test-Path $mirror) -and (Test-Path (Split-Path $mirror -Parent))) {
        if ($PSCmdlet.ShouldProcess("$mirror -> $Destination", 'Create mirror junction')) {
            cmd /c mklink /J "$mirror" "$Destination" | Out-Host
        }
    }
}
foreach ($target in $targets) {
    if ((Test-Path $target) -and ((Get-ChildItem $target -Force -ErrorAction SilentlyContinue | Select-Object -First 1) -eq $null)) {
        if ($PSCmdlet.ShouldProcess($target, 'Remove empty leftover folder')) {
            Remove-Item $target -Force
            Write-Host "removed empty leftover: $target"
        }
    } elseif (Test-Path $target) {
        Write-Warning "leftover folder still exists and is NOT empty (check manually): $target"
    }
}
Write-Host "`nDone. Project now lives in: $Destination"
