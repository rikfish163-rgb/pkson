param(
    [switch]$SkipCapture,
    [switch]$SaveBaseline,
    [string]$GodotConsole = "C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe",
    [string]$GodotGui = "C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe",
    [string]$RepoRoot = "e:\hacker\pkson",
    [string]$OutRoot = "e:\hacker\pkson\build\unruly_stage0",
    [int]$TestTimeoutMs = 45000,
    [int]$CaptureTimeoutMs = 120000
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ProjDir = Join-Path $RepoRoot "unruly_words"
$LogsDir = Join-Path $OutRoot "logs"
$GalleryLatest = Join-Path $OutRoot "gallery_latest"
$GalleryBaseline = Join-Path $OutRoot "gallery_baseline"
$BaselineTestsPath = Join-Path $OutRoot "baseline_tests.json"
$ReportPath = Join-Path $OutRoot "gate_report.json"

New-Item -ItemType Directory -Force -Path $OutRoot, $LogsDir, $GalleryLatest | Out-Null

$ErrorRegex = 'SCRIPT ERROR:|Parse Error:|Compile Error:|^\s*ERROR:|ObjectDB instances (were )?leaked at exit|resources still in use at exit|RID allocations of type .* were leaked'
$FailRegex = 'failed=[1-9][0-9]*|^\s*FAIL[\s:]|ASSERT_FAIL'

function Get-GitInfo {
    param([string]$Root)
    $sha = (& git -C $Root rev-parse --short HEAD 2>$null | Out-String).Trim()
    if (-not $sha) { $sha = "UNKNOWN" }
    $statusLines = @(& git -C $Root status --porcelain 2>$null | Where-Object { $_ -and $_.Trim() -ne "" })
    return @{
        sha = $sha
        dirty = ($statusLines.Count -gt 0)
        dirty_count = $statusLines.Count
    }
}

function Invoke-BoundedProcess {
    param(
        [string]$FilePath,
        [string[]]$Arguments,
        [int]$TimeoutMs,
        [string]$LogFile
    )
    $tmpOut = [System.IO.Path]::GetTempFileName()
    $tmpErr = [System.IO.Path]::GetTempFileName()
    $result = @{ timed_out = $false; exit_code = -1; text = "" }
    try {
        $p = Start-Process -FilePath $FilePath -ArgumentList $Arguments -NoNewWindow -PassThru -RedirectStandardOutput $tmpOut -RedirectStandardError $tmpErr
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
        Set-Content -Path $LogFile -Value $combined -Encoding UTF8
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
$tsUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

# --- G0_STRUCTURE ---
$projFiles = @(Get-ChildItem -Path $ProjDir -Recurse -Filter "project.godot" -ErrorAction SilentlyContinue)
$g0Log = Join-Path $LogsDir "g0_structure.log"
$g0Msg = "project.godot count=$($projFiles.Count); git_head=$($gitInfo.sha); git_dirty=$($gitInfo.dirty) ($($gitInfo.dirty_count) entries)"
Set-Content -Path $g0Log -Value $g0Msg -Encoding UTF8
$g0Status = if ($projFiles.Count -eq 1 -and (Test-Path $GodotConsole)) { "PASS" } else { "REJECT" }
$gates["G0_STRUCTURE"] = @{
    status = $g0Status
    summary = $g0Msg
    log = "g0_structure.log"
}

# --- G1_ZERO_VOICE ---
$g1Hits = @()
$scanDirs = @(
    (Join-Path $ProjDir "scripts"),
    (Join-Path $ProjDir "data")
)
$reusedDir = Join-Path $ProjDir "assets\reused_v9"
if (Test-Path $reusedDir) { $scanDirs += $reusedDir }
$voicePattern = 'assets/audio/voices|assets\\audio\\voices|wechat_voice_bar|mic_presence_sensor|story_voice_bindings|hero_lines_manifest|voice_manifest'
foreach ($d in $scanDirs) {
    if (-not (Test-Path $d)) { continue }
    $files = Get-ChildItem -Path $d -Recurse -File -Include *.gd,*.json,*.tscn,*.tres -ErrorAction SilentlyContinue
    foreach ($f in $files) {
        $matches = Select-String -Path $f.FullName -Pattern $voicePattern -ErrorAction SilentlyContinue
        foreach ($m in $matches) {
            $rel = $f.FullName.Substring($RepoRoot.Length + 1)
            $g1Hits += "${rel}:$($m.LineNumber): $($m.Line.Trim())"
        }
    }
}
$reusedVoicesDir = Join-Path $ProjDir "assets\reused_v9\audio\voices"
if (Test-Path $reusedVoicesDir) { $g1Hits += "FORBIDDEN_DIR_EXISTS: $reusedVoicesDir" }
$g1Log = Join-Path $LogsDir "g1_zero_voice.log"
if ($g1Hits.Count -eq 0) {
    Set-Content -Path $g1Log -Value "OK: 0 forbidden voice references found." -Encoding UTF8
    $g1Status = "PASS"
    $g1Summary = "0 forbidden voice refs"
} else {
    Set-Content -Path $g1Log -Value ($g1Hits -join "`n") -Encoding UTF8
    $g1Status = "REJECT"
    $g1Summary = "$($g1Hits.Count) forbidden voice refs found"
}
$gates["G1_ZERO_VOICE"] = @{
    status = $g1Status
    summary = $g1Summary
    log = "g1_zero_voice.log"
}

# --- G2_BOOT_COMPILE ---
$g2BootLog = Join-Path $LogsDir "g2_boot.log"
$bootRes = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--quit-after", "3") -TimeoutMs $TestTimeoutMs -LogFile $g2BootLog
$bootErrHits = @(($bootRes.text -split "`r?`n") | Where-Object { $_ -match $ErrorRegex })

$compileScript = Join-Path $RepoRoot ".agents\skills\godot-gdscript\assets\check_scripts_compile.gd"
$g2CompileLog = Join-Path $LogsDir "g2_compile.log"
$compileOk = $true
$compileSummary = "compile script skipped"
if (Test-Path $compileScript) {
    $compRes = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--script", $compileScript) -TimeoutMs $TestTimeoutMs -LogFile $g2CompileLog
    $compErrHits = @(($compRes.text -split "`r?`n") | Where-Object { $_ -match $ErrorRegex })
    $hasBrokenZero = ($compRes.text -match 'broken:\s*0')
    $compileOk = (-not $compRes.timed_out) -and ($compRes.exit_code -eq 0) -and ($compErrHits.Count -eq 0) -and ($hasBrokenZero -or ($compRes.text -notmatch 'broken:\s*[1-9]'))
    $compileSummary = "compile exit=$($compRes.exit_code) errHits=$($compErrHits.Count) timedOut=$($compRes.timed_out)"
}
$g2Status = if ((-not $bootRes.timed_out) -and ($bootRes.exit_code -eq 0) -and ($bootErrHits.Count -eq 0) -and $compileOk) { "PASS" } else { "REJECT" }
$gates["G2_BOOT_COMPILE"] = @{
    status = $g2Status
    summary = "boot exit=$($bootRes.exit_code) errHits=$($bootErrHits.Count); $compileSummary"
    log = "g2_compile.log"
}

# --- G3_HEADLESS_TESTS ---
$allTests = @(
    "res://tests/audio_director_smoke.gd",
    "res://tests/test_title_firstpage.gd",
    "res://tests/test_heart_cursor_sandbox.gd",
    "res://tests/test_lifecycle_core.gd",
    "res://tests/test_meta_settings_domain.gd",
    "res://tests/test_soul_ledger.gd",
    "res://tests/test_state_ledger_domain.gd",
    "res://tests/test_mechanics_v8.gd",
    "res://tests/test_rehearse_compat.gd",
    "res://tests/test_v8_e2e_suite.gd"
)
$testDetails = @()
$passedTests = @()
$failedTests = @()
$tmpAppData = Join-Path $env:TEMP ("unruly_gate_" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Force -Path $tmpAppData | Out-Null
$origAppData = $env:APPDATA
$env:APPDATA = $tmpAppData
$g3Lines = @()
try {
    foreach ($t in $allTests) {
        $safeName = ($t -replace '^res://tests/', '' -replace '[^a-zA-Z0-9_]', '_')
        $tLog = Join-Path $LogsDir "g3_${safeName}.log"
        $res = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjDir, "--script", $t) -TimeoutMs $TestTimeoutMs -LogFile $tLog
        $errCount = @(($res.text -split "`r?`n") | Where-Object { $_ -match $ErrorRegex }).Count
        $failCount = @(($res.text -split "`r?`n") | Where-Object { $_ -match $FailRegex }).Count
        $ok = (-not $res.timed_out) -and ($res.exit_code -eq 0) -and ($errCount -eq 0) -and ($failCount -eq 0)
        if ($ok) { $passedTests += $t } else { $failedTests += $t }
        $statusWord = if ($ok) { "PASS" } else { "REJECT" }
        $g3Lines += "[$statusWord] $t (exit=$($res.exit_code) timedOut=$($res.timed_out) err=$errCount fail=$failCount)"
        $testDetails += @{
            test = $t
            status = $statusWord
            exit_code = $res.exit_code
            timed_out = $res.timed_out
            err_hits = $errCount
            fail_hits = $failCount
            log = "g3_${safeName}.log"
        }
    }
} finally {
    $env:APPDATA = $origAppData
    Remove-Item -Recurse -Force $tmpAppData -ErrorAction SilentlyContinue
}
$baselineCount = $allTests.Count
if (Test-Path $BaselineTestsPath) {
    try {
        $bt = Get-Content -Path $BaselineTestsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -ne $bt.passing_count) { $baselineCount = [int]$bt.passing_count }
    } catch {}
}
$g3SummaryLog = Join-Path $LogsDir "g3_tests_summary.log"
Set-Content -Path $g3SummaryLog -Value ($g3Lines -join "`n") -Encoding UTF8
$shrinkDetected = ($passedTests.Count -lt $baselineCount)
if ($SaveBaseline) {
    $baselineObj = @{
        schema = "unruly.baseline_tests.v1"
        git_head_sha = $gitInfo.sha
        passing_count = $passedTests.Count
        failing_count = $failedTests.Count
        tests = $passedTests
        known_failing = $failedTests
    }
    Set-Content -Path $BaselineTestsPath -Value ($baselineObj | ConvertTo-Json -Depth 5) -Encoding UTF8
    $baselineCount = $passedTests.Count
    $shrinkDetected = $false
}
$g3Status = if (($failedTests.Count -eq 0) -and (-not $shrinkDetected)) { "PASS" } else { "REJECT" }
$gates["G3_HEADLESS_TESTS"] = @{
    status = $g3Status
    summary = "$($passedTests.Count)/$($allTests.Count) pass (baseline=$baselineCount)"
    log = "g3_tests_summary.log"
    details = $testDetails
}

# --- G4_GPU_GALLERY ---
$g4Log = Join-Path $LogsDir "g4_gpu_gallery.log"
$gpuVerified = $false
if ($SkipCapture) {
    Set-Content -Path $g4Log -Value "SKIPPED via -SkipCapture" -Encoding UTF8
    $gates["G4_GPU_GALLERY"] = @{
        status = "NOT_RUN"
        summary = "skipped (-SkipCapture)"
        log = "g4_gpu_gallery.log"
        gpu_verified = $false
    }
} elseif (-not (Test-Path $GodotGui)) {
    Set-Content -Path $g4Log -Value "Missing Godot GUI exe: $GodotGui" -Encoding UTF8
    $gates["G4_GPU_GALLERY"] = @{
        status = "NOT_RUN"
        summary = "missing Godot GUI binary"
        log = "g4_gpu_gallery.log"
        gpu_verified = $false
    }
} else {
    Get-ChildItem -Path $GalleryLatest -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    $capRes = Invoke-BoundedProcess -FilePath $GodotGui -Arguments @("--audio-driver", "Dummy", "--path", $ProjDir, "--script", "res://tools/capture_v8_gallery.gd", "--", "--out-dir", $GalleryLatest, "--head-sha=$($gitInfo.sha)") -TimeoutMs $CaptureTimeoutMs -LogFile $g4Log
    $capErrHits = @(($capRes.text -split "`r?`n") | Where-Object { $_ -match $ErrorRegex })
    $manifestPath = Join-Path $GalleryLatest "gallery_manifest.json"
    $verifyNotes = @()
    $okCap = (-not $capRes.timed_out) -and ($capRes.exit_code -eq 0) -and ($capErrHits.Count -eq 0)
    if (-not $okCap) {
        $verifyNotes += "capture process failed: exit=$($capRes.exit_code) timedOut=$($capRes.timed_out) errHits=$($capErrHits.Count)"
    }
    if (-not (Test-Path $manifestPath)) {
        $okCap = $false
        $verifyNotes += "missing gallery_manifest.json"
    } else {
        try {
            $mf = Get-Content -Path $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if (-not $mf.ok) { $okCap = $false; $verifyNotes += "manifest.ok is false" }
            if ([int]$mf.count -ne 14) { $okCap = $false; $verifyNotes += "manifest.count=$($mf.count) (expected 14)" }
            if ($mf.git_head_sha -ne $gitInfo.sha) { $okCap = $false; $verifyNotes += "manifest SHA=$($mf.git_head_sha) != HEAD=$($gitInfo.sha)" }
            if (@($mf.shots).Count -ne 14) { $okCap = $false; $verifyNotes += "manifest.shots count != 14" }
            foreach ($s in $mf.shots) {
                $pngPath = Join-Path $GalleryLatest $s.filename
                if (-not (Test-Path $pngPath)) {
                    $okCap = $false
                    $verifyNotes += "missing PNG: $($s.filename)"
                    continue
                }
                $dims = Get-PngDimensions -Path $pngPath
                if ($dims.w -ne 1280 -or $dims.h -ne 720) {
                    $okCap = $false
                    $verifyNotes += "bad dims for $($s.filename): $($dims.w)x$($dims.h)"
                }
                $diskHash = (Get-FileHash -Path $pngPath -Algorithm SHA256).Hash.ToLower()
                $mfHash = ([string]$s.sha256).ToLower()
                if ($diskHash -ne $mfHash) {
                    $okCap = $false
                    $verifyNotes += "sha256 mismatch for $($s.filename)"
                }
            }
        } catch {
            $okCap = $false
            $verifyNotes += "manifest parse error: $_"
        }
    }
    if ($okCap) {
        $gpuVerified = $true
        $g4Status = "PASS"
        $g4Summary = "14/14 1280x720 PNGs + SHA256 manifest verified"
        if ($SaveBaseline) {
            New-Item -ItemType Directory -Force -Path $GalleryBaseline | Out-Null
            Get-ChildItem -Path $GalleryBaseline -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
            Copy-Item -Path (Join-Path $GalleryLatest "*") -Destination $GalleryBaseline -Force
        }
    } else {
        $g4Status = "REJECT"
        $g4Summary = ($verifyNotes -join "; ")
        Add-Content -Path $g4Log -Value ("`n--- VERIFY NOTES ---`n" + ($verifyNotes -join "`n")) -Encoding UTF8
    }
    $gates["G4_GPU_GALLERY"] = @{
        status = $g4Status
        summary = $g4Summary
        log = "g4_gpu_gallery.log"
        gpu_verified = $gpuVerified
    }
}

# --- G5_ANTI_SLOP ---
$g5Log = Join-Path $LogsDir "g5_anti_slop.log"
$diffText = (& git -C $RepoRoot diff -U0 -- unruly_words/scripts 2>$null | Out-String)
$slopHits = @()
if ($diffText) {
    $currentFile = ""
    foreach ($line in ($diffText -split "`r?`n")) {
        if ($line -match '^\+\+\+ b/(.*)$') {
            $currentFile = $Matches[1]
        } elseif ($line -match '^\+[^+]' -and $line -match '\b(TODO|HACK|workaround|FIXME)\b') {
            $slopHits += "${currentFile}: $($line.Substring(1).Trim())"
        }
    }
}
if ($slopHits.Count -eq 0) {
    Set-Content -Path $g5Log -Value "OK: 0 slop markers in new diff lines." -Encoding UTF8
    $g5Status = "PASS"
    $g5Summary = "0 slop hits in diff"
} else {
    Set-Content -Path $g5Log -Value ($slopHits -join "`n") -Encoding UTF8
    $g5Status = "REJECT"
    $g5Summary = "$($slopHits.Count) slop markers in new diff"
}
$gates["G5_ANTI_SLOP"] = @{
    status = $g5Status
    summary = $g5Summary
    log = "g5_anti_slop.log"
}

# --- Aggregate 3-state verdict (NO PASS_WITH_FIXES) ---
$statuses = @($gates.Values | ForEach-Object { $_.status })
if ($statuses -contains "REJECT") {
    $overall = "REJECT"
} elseif ($statuses -contains "NOT_RUN") {
    $overall = "NOT_RUN"
} else {
    $overall = "PASS"
}

$failedItems = @()
foreach ($k in $gates.Keys) {
    if ($gates[$k].status -ne "PASS") { $failedItems += "${k}:$($gates[$k].status)" }
}

$report = @{
    schema = "unruly.gate_report.v1"
    ts = $tsUtc
    git_head_sha = $gitInfo.sha
    git_dirty = $gitInfo.dirty
    git_dirty_count = $gitInfo.dirty_count
    overall_status = $overall
    gpu_verified = $gpuVerified
    failed_items = $failedItems
    gates = $gates
}
Set-Content -Path $ReportPath -Value ($report | ConvertTo-Json -Depth 6) -Encoding UTF8

Write-Output "=== UNRULY_WORDS GATE REPORT ==="
Write-Output "HEAD=$($gitInfo.sha) DIRTY=$($gitInfo.dirty) ($($gitInfo.dirty_count)) OVERALL=$overall GPU=$gpuVerified"
foreach ($k in $gates.Keys) {
    Write-Output ("  {0,-20} [{1,-7}] {2}" -f $k, $gates[$k].status, $gates[$k].summary)
}
Write-Output "Report: $ReportPath"

if ($overall -eq "PASS") { exit 0 }
elseif ($overall -eq "NOT_RUN") { exit 2 }
else { exit 1 }
