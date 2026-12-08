# Copyright (c) 2026 taitoz
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Builds the installer payload in installer/stage/ from an allowlist of repo
# paths. The stage tree is what setup.iss packages; _excluded/, dev tools,
# git/runtime files and third-party binaries never enter it.
#
# Usage:
#   .\installer\stage.ps1              build installer\stage
#   .\installer\stage.ps1 -WhatIf      dry run

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$RepoRoot,
    [string]$StageDir
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not $RepoRoot) { $RepoRoot = Split-Path $PSScriptRoot -Parent }
if (-not $StageDir) { $StageDir = Join-Path $PSScriptRoot 'stage' }

$PayloadDir = Join-Path $StageDir 'payload'

# Allowlist: repo-relative paths copied verbatim into the payload.
$Include = @(
    'mpv.conf',
    'input.conf',
    'profiles.conf',
    'vr_profiles.conf',
    'README.md',
    'LICENSE',
    'THIRD_PARTY.md',
    'scripts',
    'shaders',
    'script-opts',
    'fonts',
    'licenses'
)

# mpv-forward end-user scripts (PowerShell sources only — no Cargo/bin).
$ForwardTools = @(
    'tools/mpv-forward/Register-MpvForward.ps1',
    'tools/mpv-forward/RemoveStockPlayers.ps1',
    'tools/mpv-forward/Copy-MpvIcon.ps1',
    'tools/mpv-forward/README.md'
)

$MpvForwardExe = 'tools/mpv-forward/bin/mpv-forward.exe'

# --- Sanity: required sources exist -------------------------------------------
$missing = @()
foreach ($p in ($Include + $ForwardTools + $MpvForwardExe)) {
    if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $p))) { $missing += $p }
}
if ($missing) {
    throw "Missing required payload sources:`n  $($missing -join "`n  ")"
}

# --- Rebuild stage -------------------------------------------------------------
if (Test-Path -LiteralPath $StageDir) {
    if ($PSCmdlet.ShouldProcess($StageDir, 'Remove previous staging tree')) {
        Remove-Item -LiteralPath $StageDir -Recurse -Force
    }
}
New-Item -ItemType Directory -Path $PayloadDir -Force | Out-Null

foreach ($p in $Include) {
    $dst = Join-Path $PayloadDir $p
    if ($PSCmdlet.ShouldProcess($dst, "Copy $p")) {
        Copy-Item -LiteralPath (Join-Path $RepoRoot $p) -Destination $dst -Recurse -Force
    }
}

foreach ($p in $ForwardTools) {
    $dst = Join-Path $PayloadDir $p
    New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
    if ($PSCmdlet.ShouldProcess($dst, "Copy $p")) {
        Copy-Item -LiteralPath (Join-Path $RepoRoot $p) -Destination $dst -Force
    }
}

# mpv-forward.exe is staged at stage root: the installer places it beside
# mpv.exe (player dir), not inside portable_config.
Copy-Item -LiteralPath (Join-Path $RepoRoot $MpvForwardExe) -Destination (Join-Path $StageDir 'mpv-forward.exe') -Force

# --- Payload checks ------------------------------------------------------------
$violations = @()

$patterns = '_excluded', '.git', 'ziggy', 'bootstrap', '__pycache__', 'Cargo', 'evafast', 'ytsub', 'cycle-commands', 'reload.lua', 'Film grain', 'vr_rst', 'vr_vsr'
Get-ChildItem -LiteralPath $PayloadDir -Recurse -Force | ForEach-Object {
    $rel = $_.FullName.Substring($PayloadDir.Length + 1)
    foreach ($pat in $patterns) {
        if ($rel -match [regex]::Escape($pat)) { $violations += "$rel (matched '$pat')" }
    }
}
# Foreign binaries: no exe/dll/sys inside the payload at all.
Get-ChildItem -LiteralPath $PayloadDir -Recurse -File | Where-Object { $_.Extension -in '.exe','.dll','.sys' } | ForEach-Object {
    $violations += "$($_.FullName.Substring($PayloadDir.Length + 1)) (binary in payload)"
}

if ($violations) {
    Remove-Item -LiteralPath $StageDir -Recurse -Force -ErrorAction SilentlyContinue
    throw "Staging allowlist violation:`n  $($violations -join "`n  ")"
}

$count = (Get-ChildItem -LiteralPath $PayloadDir -Recurse -File | Measure-Object).Count
$sizeMB = [math]::Round(((Get-ChildItem -LiteralPath $PayloadDir -Recurse -File | Measure-Object Length -Sum).Sum + (Get-Item (Join-Path $StageDir 'mpv-forward.exe')).Length) / 1MB, 1)
Write-Host "Staged $count files ($sizeMB MB) into $StageDir" -ForegroundColor Green
