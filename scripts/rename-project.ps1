<#
.SYNOPSIS
  Renames the real project directory (default: ...\Projects\TWS-API-Build)
  so the project is one self-contained folder with the agreed name.

.DESCRIPTION
  Run this on the HOST machine in a normal PowerShell window (Start menu /
  Windows Terminal - NOT the integrated terminal inside OpenCode), after
  closing Visual Studio and OpenCode.

  The script determines the project directory from its own location first
  (the folder containing scripts\), then:
    * real directory (normal host layout): renamed in place to
      ...\Projects\TWS-API-Build;
    * junction with a visible target: the target folder is moved and the
      old junction links are removed.

  Safety: inside an agent sandbox the OPENCODE_SESSION_ID environment
  variable is set and the real folders are not visible. The script then
  aborts without changing anything and tells you how to run it properly.

.EXAMPLE
  # In a NORMAL PowerShell window (prompt must NOT show C:\Users\Opencode):
  cd "D:\Users\andre\Projects\TWS API 1050.02"
  .\scripts\rename-project.ps1 -WhatIf
  .\scripts\rename-project.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Destination = 'D:\Users\andre\Projects\TWS-API-Build',
    [switch]$KeepMirrorJunction
)

$ErrorActionPreference = 'Stop'

if (-not [string]::IsNullOrWhiteSpace($env:OPENCODE_SESSION_ID)) {
    Write-Error @"
This terminal belongs to an OpenCode agent sandbox (OPENCODE_SESSION_ID is set,
prompt shows C:\Users\Opencode\...). From here the real folders are not visible
and the script must not move anything.

Do this instead:
  1. Close OpenCode and Visual Studio completely.
  2. Open a NORMAL PowerShell window from the Start menu (not in OpenCode).
     Check: $env:OPENCODE_SESSION_ID should print nothing, and the prompt
     should show your own user path (e.g. PS C:\Users\andre>).
  3. Run:
       cd "D:\Users\andre\Projects\TWS API 1050.02"
       .\scripts\rename-project.ps1 -WhatIf
       .\scripts\rename-project.ps1
Nothing was changed.
"@
}

# The project directory is the folder containing this script's folder.
$scriptProjectDir = Split-Path $PSScriptRoot -Parent
if (-not (Test-Path "$scriptProjectDir\CMakeLists.txt")) {
    throw "Sanity check failed: $scriptProjectDir does not look like this project (no CMakeLists.txt). Nothing changed."
}

$candidates = @(
    $scriptProjectDir,
    'D:\Users\andre\Projects\TWS API 1050.02',
    (Get-Location).Path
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
        $invisibleTargets += $target
    } else {
        $realDirs += $path
    }
}

# Fallback: on a real host the script's own folder IS the real directory,
# even if PowerShell reports a phantom junction target for it.
if ($realDirs.Count -eq 0 -and $junctions.Count -eq 0 -and (Test-Path "$scriptProjectDir\CMakeLists.txt")) {
    Write-Host "Treating script location as the real project directory: $scriptProjectDir"
    $realDirs += $scriptProjectDir
}

if ($realDirs.Count -eq 0 -and $junctions.Count -eq 0) {
    Write-Error @"
No real project directory found, and junction target(s) are not visible from here:
$($invisibleTargets -join ', ')
Run this script on the host in a normal PowerShell (close Visual Studio and
OpenCode first), from:
  cd "D:\Users\andre\Projects\TWS API 1050.02"
Nothing was changed.
"@
}

# --- Case 1: real directory (normal host layout) ---------------------------
if ($realDirs.Count -gt 0) {
    $source = @($realDirs | Where-Object { $_ -eq $scriptProjectDir }) | Select-Object -First 1
    if (-not $source) { $source = @($realDirs | Where-Object { $_ -like '*andre*' }) | Select-Object -First 1 }
    if (-not $source) { $source = $realDirs[0] }
    if ($source -eq $Destination) {
        Write-Host "Already renamed: $source"
        return
    }
    if (Test-Path $Destination) {
        throw "Destination already exists: $Destination - remove it or choose another -Destination."
    }
    if ($PSCmdlet.ShouldProcess("$source -> $Destination", 'Rename real project directory')) {
        # Leave the folder being renamed before moving it.
        Set-Location (Split-Path $source -Parent)
        Move-Item $source $Destination
        Write-Host "renamed: $source -> $Destination"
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
