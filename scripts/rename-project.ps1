<#
.SYNOPSIS
  Renames the underlying project folder (default: TWS-API-Build) while keeping
  the existing junction paths (C:/D: ...\TWS API 1050.02) working.

.DESCRIPTION
  Run AFTER closing Visual Studio and other programs using this folder.
  For every junction that points at this project, the *target* folder is
  renamed and the junction is recreated with the same name, so existing
  session paths keep resolving. Real (non-junction) directories are renamed
  in place; reopen your session from the new path afterwards.

  Always run with -WhatIf first to preview.
#>
[CmdletBinding(SupportsShouldProcess)]
param([string]$NewName = 'TWS-API-Build')

$ErrorActionPreference = 'Stop'
$candidates = @(
    (Get-Location).Path,
    'C:\Users\Opencode\Projects\TWS API 1050.02',
    'D:\Users\andre\Projects\TWS API 1050.02'
) | Select-Object -Unique

$movedTargets = @()
foreach ($path in $candidates) {
    if (-not (Test-Path $path)) { continue }
    $item = Get-Item $path -Force
    # PowerShell 5.1 leaves LinkType empty for some junctions; a non-empty
    # Target property is the reliable signal there.
    if ($item.LinkType -in 'Junction', 'SymbolicLink' -or $item.Target) {
        $target = @($item.Target)[0]
        $newTarget = Join-Path (Split-Path $target -Parent) $NewName
        if ($target -in $movedTargets) { continue }
        if (Test-Path $newTarget) {
            Write-Host "exists already, skipping rename: $newTarget"
            $movedTargets += $target
            continue
        }
        if (-not (Test-Path $target)) {
            Write-Warning "junction target missing (already renamed?): $path -> $target"
            continue
        }
        if ($PSCmdlet.ShouldProcess("$target -> $newTarget", "Rename project folder")) {
            Move-Item $target $newTarget
            $movedTargets += $target
            Write-Host "renamed: $target -> $newTarget"
        }
        if ($PSCmdlet.ShouldProcess("$path -> $newTarget", "Recreate junction")) {
            Remove-Item $path -Force
            New-Item -ItemType Junction -Path $path -Target $newTarget | Out-Null
            Write-Host "junction recreated: $path -> $newTarget"
        }
    }
    elseif ($item.Name -ne $NewName) {
        $newPath = Join-Path (Split-Path $path -Parent) $NewName
        if ($PSCmdlet.ShouldProcess("$path -> $newPath", "Rename project folder")) {
            Move-Item $path $newPath
            Write-Host "renamed: $path -> $newPath (reopen your session from the new path)"
        }
    }
}
Write-Host "`nDone. Afterwards: rebuild (at least configure+build one variant) - the installed static config contains an absolute libbid path that breaks after a rename."
