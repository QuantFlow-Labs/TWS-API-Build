<#
.SYNOPSIS
  Turns the project into ONE real directory (default:
  D:\Users\andre\Projects\TWS-API-Build) and removes the old junctions
  (... \Projects\TWS API 1050.02) plus the old root folders
  (C:\TWS API 1050.02 / D:\TWS API 1050.02), so nothing project-related
  remains outside the project directory.

.DESCRIPTION
  Run this on the HOST machine (not from inside an agent sandbox), after
  closing Visual Studio and any OpenCode session that has this folder open.
  The script:
    1. Finds the junction(s) .. \Projects\TWS API 1050.02 and their targets.
    2. Moves the real folder to -Destination (default
       D:\Users\andre\Projects\TWS-API-Build). If both junctions point at
       the same underlying folder, it is moved once.
    3. Removes the old junction links (link only, never the content).
    4. Removes leftover empty root folders (C:\TWS API 1050.02 /
       D:\TWS API 1050.02) if they are empty; non-empty leftovers are
       reported, never deleted automatically.
    5. Optionally (-KeepMirrorJunction) creates ONE junction
       C:\Users\Opencode\Projects\TWS-API-Build -> the real directory, so
       agent tooling that expects that path keeps working.

  Safety: if no junction target is visible (e.g. run inside a sandbox whose
  mount hides the targets), the script aborts without changing anything.

.EXAMPLE
  .\scripts\rename-project.ps1 -WhatIf
  .\scripts\rename-project.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Destination = 'D:\Users\andre\Projects\TWS-API-Build',
    [switch]$KeepMirrorJunction
)

$ErrorActionPreference = 'Stop'

$candidateJunctions = @(
    'D:\Users\andre\Projects\TWS API 1050.02',
    'C:\Users\Opencode\Projects\TWS API 1050.02',
    (Get-Location).Path
) | Select-Object -Unique

$junctions = @()
$targets = @()
foreach ($path in $candidateJunctions) {
    if (-not (Test-Path $path)) { continue }
    $item = Get-Item $path -Force
    $target = @($item.Target)[0]
    if ($item.LinkType -in 'Junction', 'SymbolicLink' -or $target) {
        if ($target) {
            $junctions += [pscustomobject]@{ Path = $path; Target = $target }
            if ($target -notin $targets) { $targets += $target }
        }
    } else {
        Write-Host "not a junction (real directory already): $path"
    }
}

if ($junctions.Count -eq 0) {
    Write-Host "No junctions found. If this folder is already a real directory, nothing to do."
    return
}

$visibleTargets = @($targets | Where-Object { Test-Path $_ })
if ($visibleTargets.Count -eq 0) {
    Write-Error @"
None of the junction targets are visible from here:
$($targets -join ', ')
This happens inside agent sandboxes that mount the workspace. Run this
script on the host machine instead (close Visual Studio / OpenCode first).
Nothing was changed.
"@
}

Write-Host "Junctions:"
$junctions | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Visible targets: $($visibleTargets -join ', ')"
Write-Host "Destination    : $Destination"

if (Test-Path $Destination) {
    $existing = Get-ChildItem $Destination -Force -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($existing) {
        throw "Destination already exists and is not empty: $Destination - move it aside or pick another -Destination."
    }
}

$moved = $false
foreach ($target in $visibleTargets) {
    if ($moved -and (Test-Path $Destination)) {
        # Same underlying folder via a second junction/mount: already moved.
        Write-Host "skipping (already moved, same underlying folder?): $target"
        continue
    }
    if (-not (Test-Path $target)) { continue }
    if ($PSCmdlet.ShouldProcess("$target -> $Destination", 'Move real project folder')) {
        Move-Item $target $Destination
        Write-Host "moved: $target -> $Destination"
    }
    $moved = $true
}

if (-not (Test-Path "$Destination\CMakeLists.txt")) {
    throw "Destination does not look like the project (no CMakeLists.txt): $Destination - junctions NOT removed, investigate manually."
}

# Remove the junction links only (cmd rmdir deletes the link, not content).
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

# Clean up leftover empty root folders (never non-empty ones automatically).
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
Write-Host "Next steps: reopen OpenCode from that path, run 'git status' (expect clean), then rebuild one variant, e.g.:"
Write-Host "  .\scripts\build-matrix.ps1 -Toolchains msvc -Linkages shared"
