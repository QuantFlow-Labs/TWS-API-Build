<#
.SYNOPSIS
  Renames the real project directory to TWS-API-Build (sibling rename in the
  same parent folder). Nothing moves across drives or parent folders.

.DESCRIPTION
  Run this on the HOST machine in a normal PowerShell window (Start menu /
  Windows Terminal - NOT the integrated terminal inside OpenCode), with
  Visual Studio and OpenCode closed, from the PARENT folder:

    cd "D:\Users\andre\Projects"
    .\TWS API 1050.02\scripts\rename-project.ps1 -WhatIf
    .\TWS API 1050.02\scripts\rename-project.ps1

  The project directory is taken from this script's own location. The rename
  is always a same-parent rename (metadata operation): never a cross-drive
  Move-Item, which would copy everything and then delete the source - that
  fails halfway on locked files like .git and leaves a partial copy behind.

  Safety guards (all abort without changing anything):
   * OPENCODE_SESSION_ID set (OpenCode integrated terminal), or
   * script located under a \Users\Opencode\ profile (agent sandbox), or
   * destination is not a sibling of the source folder.

  Equivalent manual route (simplest): close the apps and rename the folder
  in Explorer:  TWS API 1050.02  ->  TWS-API-Build.

.EXAMPLE
  # In a NORMAL PowerShell window, from D:\Users\andre\Projects:
  .\TWS API 1050.02\scripts\rename-project.ps1 -WhatIf
  .\TWS API 1050.02\scripts\rename-project.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$NewName = 'TWS-API-Build'
)

$ErrorActionPreference = 'Stop'

$scriptProjectDir = Split-Path $PSScriptRoot -Parent

function Abort-Sandbox([string]$Why) {
    Write-Error @"
$Why
This terminal is inside an agent sandbox; the real folders are not visible
or not safe to move from here.

Do this instead:
  1. Close OpenCode and Visual Studio completely.
  2. Open a NORMAL PowerShell from the Start menu (not in OpenCode).
     Check: the prompt must NOT show C:\Users\Opencode\...
  3. Run:
       cd "D:\Users\andre\Projects"
       & '.\TWS API 1050.02\scripts\rename-project.ps1' -WhatIf
       & '.\TWS API 1050.02\scripts\rename-project.ps1'
     (or simply rename the folder in Explorer.)
Nothing was changed.
"@
}

if (-not [string]::IsNullOrWhiteSpace($env:OPENCODE_SESSION_ID)) {
    Abort-Sandbox "OPENCODE_SESSION_ID is set - this is an OpenCode terminal."
}
if ($scriptProjectDir -like '*\Users\Opencode\*') {
    Abort-Sandbox "Script is located under an agent profile path: $scriptProjectDir"
}

if (-not (Test-Path "$scriptProjectDir\CMakeLists.txt")) {
    throw "Sanity check failed: $scriptProjectDir does not look like this project (no CMakeLists.txt). Nothing changed."
}

$parent = Split-Path $scriptProjectDir -Parent
$destination = Join-Path $parent $NewName

if ((Split-Path $destination) -ne $parent) {
    throw "Internal error: destination $destination is not a sibling of $scriptProjectDir. Refusing cross-directory move."
}
if ((Split-Path $destination -Qualifier) -ne (Split-Path $scriptProjectDir -Qualifier)) {
    throw "Internal error: destination is on another drive. Refusing cross-drive move (copy+delete is unsafe)."
}

if ((Split-Path $scriptProjectDir -Leaf) -eq $NewName) {
    Write-Host "Already renamed: $scriptProjectDir"
    return
}
if (Test-Path $destination) {
    throw "Destination already exists: $destination - remove it or choose another -NewName."
}

Write-Host "Project directory (from script location): $scriptProjectDir"
Write-Host "New name                      : $NewName"
Write-Host "Destination (sibling rename)  : $destination"

if ($PSCmdlet.ShouldProcess("$scriptProjectDir -> $destination", 'Rename project directory')) {
    # Leave the folder being renamed before moving it.
    Set-Location $parent
    Move-Item -LiteralPath $scriptProjectDir -Destination $destination
    Write-Host "renamed: $scriptProjectDir -> $destination"
}

Write-Host "`nDone. Reopen OpenCode from $destination, then run 'git status' (expect clean) and rebuild one variant:"
Write-Host "  .\scripts\build-matrix.ps1 -Toolchains msvc -Linkages shared"
