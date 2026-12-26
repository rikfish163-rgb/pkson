<#
.SYNOPSIS
    Atomically roll back a Swarm V3 mainline branch to a tagged iteration snapshot.
.DESCRIPTION
    PowerShell 5.1 compatible rollback helper:
    1. Validates target tag exists.
    2. Verifies clean working tree unless -Force is passed.
    3. Creates a safety tag pre-rollback-<yyyyMMdd-HHmmss> at current HEAD.
    4. Checks out -MainlineBranch and runs git reset --hard $ToTag.
    5. Restores build/swarm_v3/DESIGN_LEDGER.json and gallery_baseline/ from releases/$ToTag/ if present.
    6. Regenerates build/swarm_v3/active.md and prints undo instructions.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ToTag,

    [string]$RepoRoot = "",

    [string]$MainlineBranch = "swarm/ultimate-fusion",

    [switch]$DryRun,

    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
} else {
    $RepoRoot = (Resolve-Path $RepoRoot).Path
}

function Invoke-GitChecked {
    param([string[]]$GitArgs)
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & git -C $RepoRoot @GitArgs 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevPref
    }
    $text = ($output | ForEach-Object { "$_" }) -join "`n"
    if ($exitCode -ne 0) {
        throw "git $($GitArgs -join ' ') failed (exit $exitCode): $($text.Trim())"
    }
    return $text.Trim()
}

# 1. Validate tag exists.
$prevPref = $ErrorActionPreference
$ErrorActionPreference = "Continue"
& git -C $RepoRoot rev-parse -q --verify "refs/tags/$ToTag" > $null 2>&1
$tagCheckExit = $LASTEXITCODE
$ErrorActionPreference = $prevPref
if ($tagCheckExit -ne 0) {
    Write-Error "Target tag does not exist: $ToTag"
    exit 1
}
$targetCommit = Invoke-GitChecked @("rev-parse", "refs/tags/$ToTag^{commit}")
$currentCommit = Invoke-GitChecked @("rev-parse", "HEAD")

# 2. Verify clean tree unless -Force.
$porcelain = Invoke-GitChecked @("status", "--porcelain")
if (-not [string]::IsNullOrWhiteSpace($porcelain) -and -not $Force) {
    Write-Error "Working tree is not clean. Commit/stash changes or pass -Force.`n$porcelain"
    exit 1
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$safetyTag = "pre-rollback-$stamp"
$buildDir = Join-Path $RepoRoot "build\swarm_v3"
$releaseDir = Join-Path $buildDir "releases\$ToTag"
$ledgerRelease = Join-Path $releaseDir "DESIGN_LEDGER.json"
$ledgerDest = Join-Path $buildDir "DESIGN_LEDGER.json"
$galleryDest = Join-Path $buildDir "gallery_baseline"

Write-Host "=== Swarm V3 Rollback Plan ==="
Write-Host "RepoRoot       : $RepoRoot"
Write-Host "MainlineBranch : $MainlineBranch"
Write-Host "Current HEAD   : $currentCommit"
Write-Host "Target Tag     : $ToTag ($targetCommit)"
Write-Host "Safety Tag     : $safetyTag"
Write-Host "Release Dir    : $releaseDir (exists: $(Test-Path $releaseDir))"

if ($DryRun) {
    Write-Host "[DRY RUN] No changes made."
    exit 0
}

# 3. Create safety tag (plus stash backup if dirty under -Force so work is never silently destroyed!).
Invoke-GitChecked @("tag", "-a", $safetyTag, "-m", "Safety tag before rollback to $ToTag", $currentCommit) | Out-Null
if (-not [string]::IsNullOrWhiteSpace($porcelain)) {
    Write-Warning "Dirty tree detected under -Force; saving recoverable stash before hard reset."
    Invoke-GitChecked @("stash", "push", "-u", "-m", "pre-rollback-$stamp") | Out-Null
}

# 4. Checkout mainline and hard-reset to target tag.
Invoke-GitChecked @("checkout", $MainlineBranch) | Out-Null
Invoke-GitChecked @("reset", "--hard", $ToTag) | Out-Null

# 5. Restore DESIGN_LEDGER.json & gallery_baseline/ if release snapshot exists.
if (-not (Test-Path $buildDir)) {
    New-Item -ItemType Directory -Path $buildDir -Force | Out-Null
}

if (Test-Path $ledgerRelease) {
    Copy-Item -Path $ledgerRelease -Destination $ledgerDest -Force
    Write-Host "Restored DESIGN_LEDGER.json from $ledgerRelease"
} else {
    Write-Host "Note: No snapshot DESIGN_LEDGER.json found at $ledgerRelease"
}

if (Test-Path $releaseDir) {
    $releasePngs = Get-ChildItem -Path $releaseDir -Filter "*.png" -File -ErrorAction SilentlyContinue
    if ($releasePngs) {
        if (-not (Test-Path $galleryDest)) {
            New-Item -ItemType Directory -Path $galleryDest -Force | Out-Null
        }
        Get-ChildItem -Path $galleryDest -Filter "*.png" -File -ErrorAction SilentlyContinue | Remove-Item -Force
        foreach ($png in $releasePngs) {
            Copy-Item -Path $png.FullName -Destination (Join-Path $galleryDest $png.Name) -Force
        }
        Write-Host "Restored $($releasePngs.Count) PNG(s) to $galleryDest"
    }
}

# 6. Regenerate active.md safely via env vars (zero string interpolation injection; fail closed on non-zero!).
$ledgerPy = Join-Path $RepoRoot "tools\swarm_v3\ledger.py"
if ((Test-Path $ledgerDest) -and (Test-Path $ledgerPy)) {
    $env:SWARM_REPO_ROOT = $RepoRoot
    $env:SWARM_LEDGER_DEST = $ledgerDest
    $env:SWARM_BUILD_DIR = $buildDir
    & python -c "import os, sys; sys.path.insert(0, os.environ['SWARM_REPO_ROOT']); from tools.swarm_v3.ledger import load_ledger, write_active_md; print(write_active_md(load_ledger(os.environ['SWARM_LEDGER_DEST']), os.environ['SWARM_BUILD_DIR']))"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to regenerate active.md via Python (exit $LASTEXITCODE). Rollback incomplete."
        exit 1
    }
} elseif (Test-Path $ledgerDest) {
    Write-Host "Note: tools\swarm_v3\ledger.py not present at $ToTag; skipping active.md regeneration."
}

$restoredCommit = Invoke-GitChecked @("rev-parse", "HEAD")
Write-Host ""
Write-Host "=== Rollback Complete ==="
Write-Host "Restored Tag   : $ToTag"
Write-Host "Commit SHA     : $restoredCommit"
Write-Host "Safety Tag     : $safetyTag"
Write-Host "Undo Command   : git -C `"$RepoRoot`" reset --hard $safetyTag"
exit 0
