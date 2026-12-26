param(
    [switch]$SkipCapture,
    [switch]$SaveBaseline,
    [switch]$SkipPolicyGuard,
    [switch]$StrictPolicy,
    [string]$GodotConsole = "C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe",
    [string]$GodotGui = "C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe",
    [string]$RepoRoot = "e:\hacker\pkson",
    [string]$OutRoot = "e:\hacker\pkson\build\v9_swarm",
    [string]$PythonBin = "python",
    [int]$TestTimeoutMs = 90000,
    [int]$CaptureTimeoutMs = 150000
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ProjDir = Join-Path $RepoRoot "game"
$LogsDir = Join-Path $OutRoot "logs"
$GalleryLatest = Join-Path $OutRoot "gallery_latest"
$GalleryBaseline = Join-Path $OutRoot "gallery_baseline"
$ReportPath = Join-Path $OutRoot "gate_report.json"

New-Item -ItemType Directory -Force -Path $OutRoot, $LogsDir, $GalleryLatest | Out-Null

$ErrorRegex = 'SCRIPT ERROR:|Parse Error:|Compile Error:|^\s*ERROR:|ObjectDB instances (were )?leaked at exit|resources still in use at exit|RID allocations of type .* were leaked'
$FailRegex = 'failed=[1-9][0-9]*|"assertions_failed":\s*[1-9]|"verdict":\s*"FAIL"|^\s*FAIL[\s:]|ASSERT_FAIL'

function Get-GitInfo {
    param([string]$Root)
    $sha = (& git -C $Root rev-parse --short HEAD 2>$null | Out-String).Trim()
    if (-not $sha) { $sha = "UNKNOWN" }
    $branch = (& git -C $Root rev-parse --abbrev-ref HEAD 2>$null | Out-String).Trim()
    if (-not $branch) { $branch = "UNKNOWN" }
    $statusLines = @(& git -C $Root status --porcelain 2>$null | Where-Object { $_ -and $_.Trim() -ne "" })
    return @{
        sha = $sha
        branch = $branch
        dirty = ($statusLines.Count -gt 0)
        dirty_count = $statusLines.Count
    }
}

function Invoke-BoundedProcess {
    param(
        [string]$FilePath,
        [string[]]$Arguments,
        [int]$TimeoutMs,
        [string]$LogFile,
        [string]$WorkingDirectory = ""
    )
    $tmpOut = [System.IO.Path]::GetTempFileName()
    $tmpErr = [System.IO.Path]::GetTempFileName()
    $result = @{ timed_out = $false; exit_code = -1; text = "" }
    try {
        $spArgs = @{
            FilePath = $FilePath
            ArgumentList = $Arguments
            NoNewWindow = $true
            PassThru = $true
            RedirectStandardOutput = $tmpOut
            RedirectStandardError = $tmpErr
        }
        if ($WorkingDirectory) {
            $spArgs["WorkingDirectory"] = $WorkingDirectory
        }
        $p = Start-Process @spArgs
        $null = $p.Handle
        $finished = $p.WaitForExit($TimeoutMs)
        if (-not $finished) {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
            $result.timed_out = $true
            $result.exit_code = 124
        } else {
            $p.WaitForExit()
            $result.exit_code = [int]$p.ExitCode
        }
        $outText = Get-Content -Path $tmpOut -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        $errText = Get-Content -Path $tmpErr -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        $combined = ($outText + "`n" + $errText).Trim()
        [System.IO.File]::WriteAllText($LogFile, $combined, [System.Text.UTF8Encoding]::new($false))
        $result.text = $combined
    } finally {
        Remove-Item $tmpOut, $tmpErr -Force -ErrorAction SilentlyContinue
    }
    return $result
}

function Get-PngDimensions {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 24) { return @{ w = 0; h = 0 } }
    if ($bytes[0] -ne 0x89 -or $bytes[1] -ne 0x50 -or $bytes[2] -ne 0x4E -or $bytes[3] -ne 0x47) {
        return @{ w = 0; h = 0 }
    }
    $w = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $h = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    return @{ w = $w; h = $h }
}

$gitInfo = Get-GitInfo -Root $RepoRoot
$gates = [ordered]@{}
$failedItems = @()
$tsUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

# --- G0: git_hygiene ---
$g0Hits = @()
$scanDirs = @(
    (Join-Path $ProjDir "scripts"),
    (Join-Path $ProjDir "tests"),
    (Join-Path $ProjDir "tools")
)
foreach ($d in $scanDirs) {
    if (-not (Test-Path $d)) { continue }
    $files = Get-ChildItem -Path $d -Recurse -File -Include *.gd,*.py,*.json,*.sh -ErrorAction SilentlyContinue
    foreach ($f in $files) {
        $matches = Select-String -Path $f.FullName -Pattern "/home/dianrobot" -ErrorAction SilentlyContinue
        foreach ($m in $matches) {
            $rel = $f.FullName.Substring($RepoRoot.Length + 1)
            $g0Hits += "${rel}:$($m.LineNumber): $($m.Line.Trim())"
        }
    }
}
$projFiles = @(Get-ChildItem -Path $ProjDir -Recurse -Filter "project.godot" -ErrorAction SilentlyContinue)
$g0Log = Join-Path $LogsDir "g0_git_hygiene.log"
$g0Lines = @(
    "branch=$($gitInfo.branch); git_head=$($gitInfo.sha); git_dirty=$($gitInfo.dirty) ($($gitInfo.dirty_count) entries)",
    "project.godot count=$($projFiles.Count)",
    "hardcoded /home/dianrobot hits=$($g0Hits.Count)"
) + $g0Hits
[System.IO.File]::WriteAllText($g0Log, ($g0Lines -join "`n"), [System.Text.UTF8Encoding]::new($false))
$g0Status = if ($projFiles.Count -eq 1 -and (Test-Path $GodotConsole) -and $g0Hits.Count -eq 0) { "PASS" } else { "REJECT" }
$gates["G0_GIT_HYGIENE"] = @{
    status = $g0Status
    summary = "project.godot=$($projFiles.Count), hardcoded_linux_hits=$($g0Hits.Count), branch=$($gitInfo.branch), head=$($gitInfo.sha)"
    log = "g0_git_hygiene.log"
}
if ($g0Status -eq "REJECT") { $failedItems += "G0_GIT_HYGIENE" }

# --- G1: story_and_contracts ---
$g1SubLog = Join-Path $LogsDir "g1_subtitles.log"
$g1RouteLog = Join-Path $LogsDir "g1_routes.log"
$g1SubOut = Join-Path $OutRoot "g1_subtitles.json"
$g1RouteOut = Join-Path $OutRoot "g1_routes.json"
$subScript = Join-Path $RepoRoot "tools\reboot_v9\qa\check_subtitles_and_scripts.py"
$routeScript = Join-Path $RepoRoot "tools\reboot_v9\qa\simulate_all_6_routes.py"
$storyDir = Join-Path $ProjDir "data\story"

$g1Sub = Invoke-BoundedProcess -FilePath $PythonBin -Arguments @($subScript, $storyDir, "--json", $g1SubOut) -TimeoutMs 60000 -LogFile $g1SubLog -WorkingDirectory $RepoRoot
$g1Route = Invoke-BoundedProcess -FilePath $PythonBin -Arguments @($routeScript, "--story-dir", $storyDir, "--json", $g1RouteOut) -TimeoutMs 60000 -LogFile $g1RouteLog -WorkingDirectory $RepoRoot
$g1Ok = ($g1Sub.exit_code -eq 0) -and ($g1Route.exit_code -eq 0)
$g1Status = if ($g1Ok) { "PASS" } else { "REJECT" }
$gates["G1_STORY_CONTRACTS"] = @{
    status = $g1Status
    summary = "subtitles_rc=$($g1Sub.exit_code), routes_rc=$($g1Route.exit_code)"
    log = "g1_routes.log"
}
if ($g1Status -eq "REJECT") { $failedItems += "G1_STORY_CONTRACTS" }

# --- G2: godot_import_and_compile ---
$g2ImportLog = Join-Path $LogsDir "g2_import.log"
$g2CompileLog = Join-Path $LogsDir "g2_compile.log"
$g2BusesLog = Join-Path $LogsDir "g2_audio_buses.log"

$g2Import = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--import") -TimeoutMs 120000 -LogFile $g2ImportLog
$compileScript = Join-Path $RepoRoot ".agents\skills\godot-gdscript\assets\check_scripts_compile.gd"
$busesScript = Join-Path $RepoRoot ".agents\skills\godot-audio\assets\check_audio_buses.gd"

$g2Compile = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--script", $compileScript) -TimeoutMs 90000 -LogFile $g2CompileLog
$g2Buses = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--script", $busesScript) -TimeoutMs 60000 -LogFile $g2BusesLog

$g2ErrHits = 0
foreach ($txt in @($g2Import.text, $g2Compile.text, $g2Buses.text)) {
    if ($txt -match $ErrorRegex) { $g2ErrHits++ }
}
$g2Ok = ($g2Import.exit_code -eq 0) -and ($g2Compile.exit_code -eq 0) -and ($g2Buses.exit_code -eq 0) -and ($g2ErrHits -eq 0)
$g2Status = if ($g2Ok) { "PASS" } else { "REJECT" }
$gates["G2_GODOT_COMPILE"] = @{
    status = $g2Status
    summary = "import_rc=$($g2Import.exit_code), compile_rc=$($g2Compile.exit_code), buses_rc=$($g2Buses.exit_code), err_hits=$g2ErrHits"
    log = "g2_compile.log"
}
if ($g2Status -eq "REJECT") { $failedItems += "G2_GODOT_COMPILE" }

# --- G3: headless_tests (8 suites) ---
$suites = @(
    "tests/test_domain_and_routing.gd",
    "tests/test_audio_and_zero_mic.gd",
    "tests/test_full_playthrough_e2e.gd",
    "tests/unit/domain_smoke_test.gd",
    "tests/unit/scene_transition_bridge_test.gd",
    "tests/unit/test_prop_stage_rendering.gd",
    "tests/unit/test_save_and_export_integrity.gd",
    "tests/unit/test_ui_accessibility_matrix.gd"
)
$g3Passed = 0
$g3Failed = 0
$g3Details = @()
$g3SummaryLines = @()
foreach ($rel in $suites) {
    $safe = $rel -replace '[/\\]', '_'
    $logFile = Join-Path $LogsDir "g3_$safe.log"
    $fullPath = Join-Path $ProjDir ($rel -replace '/', '\')
    if (-not (Test-Path $fullPath)) {
        $g3Failed++
        $g3Details += @{ suite = $rel; status = "REJECT"; rc = -1; reason = "missing" }
        $g3SummaryLines += "[REJECT] $rel (missing)"
        continue
    }
    $r = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--script", "res://$rel") -TimeoutMs $TestTimeoutMs -LogFile $logFile
    $hasErr = ($r.text -match $ErrorRegex)
    $hasFail = ($r.text -match $FailRegex)
    if ($r.exit_code -eq 0 -and -not $hasErr -and -not $hasFail -and -not $r.timed_out) {
        $g3Passed++
        $g3Details += @{ suite = $rel; status = "PASS"; rc = $r.exit_code; log = "g3_$safe.log" }
        $g3SummaryLines += "[PASS] $rel (rc=0)"
    } else {
        $g3Failed++
        $reason = if ($r.timed_out) { "timeout" } elseif ($hasErr) { "godot_error_or_leak" } elseif ($hasFail) { "assertion_fail" } else { "rc=$($r.exit_code)" }
        $g3Details += @{ suite = $rel; status = "REJECT"; rc = $r.exit_code; reason = $reason; log = "g3_$safe.log" }
        $g3SummaryLines += "[REJECT] $rel ($reason)"
    }
}
$g3Log = Join-Path $LogsDir "g3_headless_tests.log"
[System.IO.File]::WriteAllText($g3Log, ($g3SummaryLines -join "`n"), [System.Text.UTF8Encoding]::new($false))
$g3Status = if ($g3Failed -eq 0 -and $g3Passed -eq $suites.Count) { "PASS" } else { "REJECT" }
$gates["G3_HEADLESS_TESTS"] = @{
    status = $g3Status
    summary = "$g3Passed/$($suites.Count) passed, $g3Failed failed"
    suites = $g3Details
    log = "g3_headless_tests.log"
}
if ($g3Status -eq "REJECT") { $failedItems += "G3_HEADLESS_TESTS" }

# --- G4: gpu_gallery_and_manifest ---
$gpuVerified = $false
$g4Log = Join-Path $LogsDir "g4_gpu_gallery.log"
if ($SkipCapture) {
    [System.IO.File]::WriteAllText($g4Log, "Skipped via -SkipCapture", [System.Text.UTF8Encoding]::new($false))
    $gates["G4_GPU_GALLERY"] = @{
        status = "NOT_RUN"
        summary = "Skipped via -SkipCapture"
        log = "g4_gpu_gallery.log"
    }
} else {
    $capOut = if ($SaveBaseline) { $GalleryBaseline } else { $GalleryLatest }
    New-Item -ItemType Directory -Force -Path $capOut | Out-Null
    Get-ChildItem -Path $capOut -Filter "*.png" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $capOut "gallery_manifest.json") -Force -ErrorAction SilentlyContinue

    $capRes = Invoke-BoundedProcess -FilePath $GodotGui -Arguments @("--audio-driver", "Dummy", "--path", $ProjDir, "--script", "res://tools/capture_live_gallery.gd", "--", "--memory-only", "--out-dir=$capOut") -TimeoutMs $CaptureTimeoutMs -LogFile $g4Log

    $mfPath = Join-Path $capOut "gallery_manifest.json"
    $manifestOk = $false
    $pngCount = 0
    $badShots = @()
    if ((Test-Path $mfPath) -and $capRes.exit_code -eq 0) {
        try {
            $mf = Get-Content -Path $mfPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $shots = @($mf.shots)
            $pngCount = $shots.Count
            $headMatch = ($mf.git_head_sha -eq $gitInfo.sha)
            $allOk = [bool]$mf.ok -and ($pngCount -eq 12) -and $headMatch
            foreach ($s in $shots) {
                $fp = Join-Path $capOut $s.filename
                if (-not (Test-Path $fp)) {
                    $allOk = $false
                    $badShots += "missing:$($s.filename)"
                    continue
                }
                $dim = Get-PngDimensions -Path $fp
                if ($dim.w -ne 1280 -or $dim.h -ne 720) {
                    $allOk = $false
                    $badShots += "dim:$($s.filename)=$($dim.w)x$($dim.h)"
                }
                $diskHash = (Get-FileHash -Path $fp -Algorithm SHA256).Hash.ToLower()
                if ($diskHash -ne ([string]$s.sha256).ToLower()) {
                    $allOk = $false
                    $badShots += "sha:$($s.filename)"
                }
            }
            $manifestOk = $allOk
        } catch {
            $badShots += "manifest_parse_error:$($_.Exception.Message)"
        }
    } else {
        $badShots += "rc=$($capRes.exit_code), manifest_exists=$(Test-Path $mfPath)"
    }
    $g4HasErr = ($capRes.text -match $ErrorRegex)
    $gpuVerified = $manifestOk -and (-not $g4HasErr)
    $g4Status = if ($gpuVerified) { "PASS" } else { "REJECT" }
    $gates["G4_GPU_GALLERY"] = @{
        status = $g4Status
        summary = "shots=$pngCount/12, manifest_ok=$manifestOk, err_leak=$g4HasErr, issues=$($badShots -join ';')"
        log = "g4_gpu_gallery.log"
    }
    if ($g4Status -eq "REJECT") { $failedItems += "G4_GPU_GALLERY" }
}

# --- G5: v9_policy_and_slop_guard ---
$g5Log = Join-Path $LogsDir "g5_policy_guard.log"
if ($SkipPolicyGuard) {
    $policyMsg = "Skipped via -SkipPolicyGuard (Stage 0 baseline run)"
    [System.IO.File]::WriteAllText($g5Log, $policyMsg, [System.Text.UTF8Encoding]::new($false))
    $gates["G5_POLICY_GUARD"] = @{
        status = "NOT_RUN"
        summary = $policyMsg
        log = "g5_policy_guard.log"
    }
} else {
    $violations = @()

    # 1. scene_stage_25d.gd must not force props invisible / alpha 0
    $stageFile = Join-Path $ProjDir "scripts\stage\scene_stage_25d.gd"
    if (Test-Path $stageFile) {
        $hits = @(Select-String -Path $stageFile -Pattern 'visual\.visible\s*=\s*false|visual\.modulate\s*=\s*Color\(\s*1\.0\s*,\s*1\.0\s*,\s*1\.0\s*,\s*0\.0\s*\)' -ErrorAction SilentlyContinue)
        foreach ($h in $hits) { $violations += "props_hidden:scene_stage_25d.gd:$($h.LineNumber): $($h.Line.Trim())" }
    } else {
        $violations += "missing:scene_stage_25d.gd"
    }

    # 2. tactile_prop_controller.gd must not reference DioramaRig
    $tactileFile = Join-Path $ProjDir "scripts\interaction\tactile_prop_controller.gd"
    if (Test-Path $tactileFile) {
        $hits = @(Select-String -Path $tactileFile -Pattern 'DioramaRig' -ErrorAction SilentlyContinue)
        foreach ($h in $hits) { $violations += "diorama_rig:tactile_prop_controller.gd:$($h.LineNumber): $($h.Line.Trim())" }
    } else {
        $violations += "missing:tactile_prop_controller.gd"
    }

    # 3. project.godot driver/enable_input=false
    $pgFile = Join-Path $ProjDir "project.godot"
    $pgText = Get-Content -Path $pgFile -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if ($pgText -notmatch 'driver/enable_input\s*=\s*false') {
        $violations += "mic_input_enabled:project.godot missing driver/enable_input=false"
    }

    # 4. export_presets.cfg zero record_audio=true
    $epFile = Join-Path $ProjDir "export_presets.cfg"
    $epHits = @(Select-String -Path $epFile -Pattern 'record_audio\s*=\s*true' -ErrorAction SilentlyContinue)
    foreach ($h in $epHits) { $violations += "record_audio_perm:export_presets.cfg:$($h.LineNumber): $($h.Line.Trim())" }

    # 5. story_voice_bindings.json must not bind voices/lines/ F5-TTS
    $vbFile = Join-Path $ProjDir "data\audio\story_voice_bindings.json"
    if (Test-Path $vbFile) {
        $vbHits = @(Select-String -Path $vbFile -Pattern 'voices/lines/' -ErrorAction SilentlyContinue)
        foreach ($h in $vbHits) { $violations += "f5_tts_binding:story_voice_bindings.json:$($h.LineNumber): $($h.Line.Trim())" }
    } else {
        $violations += "missing:story_voice_bindings.json"
    }

    $g5Body = if ($violations.Count -eq 0) { "0 policy violations" } else { $violations -join "`n" }
    [System.IO.File]::WriteAllText($g5Log, $g5Body, [System.Text.UTF8Encoding]::new($false))
    $g5Status = if ($violations.Count -eq 0) { "PASS" } else { "REJECT" }
    $gates["G5_POLICY_GUARD"] = @{
        status = $g5Status
        summary = "violations=$($violations.Count)"
        log = "g5_policy_guard.log"
    }
    if ($g5Status -eq "REJECT") { $failedItems += "G5_POLICY_GUARD" }
}

# --- Aggregate overall_status (3-state: PASS / REJECT / NOT_RUN) ---
$hasReject = $false
$hasNotRun = $false
foreach ($k in $gates.Keys) {
    $st = $gates[$k].status
    if ($st -eq "REJECT") { $hasReject = $true }
    elseif ($st -eq "NOT_RUN") { $hasNotRun = $true }
}
$overallStatus = if ($hasReject) { "REJECT" } elseif ($hasNotRun) { "NOT_RUN" } else { "PASS" }
if ($StrictPolicy -and $overallStatus -ne "PASS") {
    $overallStatus = "REJECT"
}

$reportObj = [ordered]@{
    schema = "v9.gates.v1"
    ts = $tsUtc
    branch = $gitInfo.branch
    git_head_sha = $gitInfo.sha
    git_dirty = $gitInfo.dirty
    overall_status = $overallStatus
    gpu_verified = $gpuVerified
    failed_items = $failedItems
    gates = $gates
}
$jsonOut = $reportObj | ConvertTo-Json -Depth 8
[System.IO.File]::WriteAllText($ReportPath, $jsonOut + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Output "=== V9 GATE REPORT ($overallStatus) head=$($gitInfo.sha) ==="
foreach ($k in $gates.Keys) {
    Write-Output ("  [{0,-7}] {1,-20} {2}" -f $gates[$k].status, $k, $gates[$k].summary)
}
if ($overallStatus -eq "REJECT") {
    exit 1
}
exit 0
