# Swarm v3 Unified Hard Gate Runner (Windows PowerShell 5.1)
# Executes G0..G7 and writes build/swarm_v3/gate_report.json (strict PASS | REJECT | NOT_RUN).
# Write strictly UTF-8 without BOM; no && / || chaining.

param(
    [string]$RepoRoot = "",
    [string]$ProjectDir = "game",
    [string]$BuildDir = "build/swarm_v3",
    [ValidateSet("baseline", "fusion")]
    [string]$Mode = "baseline",
    [string]$PlaytestScript = "",
    [string[]]$TestScenes = @(),
    [string]$BaselineDir = "",
    [int]$MinActs = 2,
    [int]$MinInteractions = 2,
    [int]$MinVerbs = 1,
    [int]$MinPlates = 2,
    [switch]$RequireHeartGrowth,
    [switch]$RequireAudioSignal,
    [switch]$AudioDummyOk,
    [switch]$SkipVideo,
    [int]$TimeoutSec = 240
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

if (-not $RepoRoot) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
}
$RepoRoot = (Resolve-Path $RepoRoot).Path
$ProjAbs = if ([System.IO.Path]::IsPathRooted($ProjectDir)) { $ProjectDir } else { Join-Path $RepoRoot $ProjectDir }
$BuildAbs = if ([System.IO.Path]::IsPathRooted($BuildDir)) { $BuildDir } else { Join-Path $RepoRoot $BuildDir }
$GatesDir = Join-Path $PSScriptRoot "gates"
$LogsDir = Join-Path $BuildAbs "logs"
$CapDir = Join-Path $BuildAbs "captures"
$ReportPath = Join-Path $BuildAbs "gate_report.json"

New-Item -ItemType Directory -Force -Path $BuildAbs, $LogsDir, $CapDir | Out-Null

function Write-Utf8NoBom {
    param([string]$Path, [string]$Text)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Text, [System.Text.UTF8Encoding]::new($false))
}

function Find-PythonExe {
    foreach ($name in @("python", "python3")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source) { return $cmd.Source }
    }
    $pyRoots = @(
        (Join-Path $env:LOCALAPPDATA "Programs\Python"),
        "C:\Python311",
        "C:\Python312",
        "C:\Python313"
    )
    foreach ($r in $pyRoots) {
        if (-not (Test-Path $r)) { continue }
        $hit = Get-ChildItem -Path $r -Filter "python.exe" -Recurse -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return ""
}

function Find-GodotBinaries {
    $console = ""
    $gui = ""

    $cmdC = Get-Command "godot_console" -ErrorAction SilentlyContinue
    if ($cmdC -and $cmdC.Source) { $console = $cmdC.Source }
    $cmdG = Get-Command "godot" -ErrorAction SilentlyContinue
    if ($cmdG -and $cmdG.Source) { $gui = $cmdG.Source }

    $wgRoot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path $wgRoot) {
        $pkgs = Get-ChildItem -Path $wgRoot -Directory -Filter "GodotEngine.GodotEngine*" -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending
        foreach ($pkg in $pkgs) {
            if (-not $console) {
                $c = Get-ChildItem -Path $pkg.FullName -Filter "*_console.exe" -Recurse -ErrorAction SilentlyContinue |
                    Select-Object -First 1
                if ($c) { $console = $c.FullName }
            }
            if (-not $gui) {
                $g = Get-ChildItem -Path $pkg.FullName -Filter "Godot_*.exe" -Recurse -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -notlike "*_console.exe" } | Select-Object -First 1
                if ($g) { $gui = $g.FullName }
            }
        }
    }
    return @{ console = $console; gui = $gui }
}

function Find-FfmpegExe {
    $cmd = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    $wgRoot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path $wgRoot) {
        $hit = Get-ChildItem -Path $wgRoot -Filter "ffmpeg.exe" -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -like "*Gyan.FFmpeg*" } |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return ""
}

function Invoke-BoundedProcess {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [int]$TimeoutSeconds = 240,
        [string]$LogFile = "",
        [string]$WorkingDirectory = "",
        [switch]$IsolateAppData
    )
    $tmpOut = [System.IO.Path]::GetTempFileName()
    $tmpErr = [System.IO.Path]::GetTempFileName()
    $tmpAppData = ""
    $prevAppData = $env:APPDATA
    $res = @{
        exit_code = -1
        timed_out = $false
        text = ""
        log_file = $LogFile
    }
    try {
        if ($IsolateAppData) {
            $tmpAppData = Join-Path ([System.IO.Path]::GetTempPath()) ("godot_appdata_" + [guid]::NewGuid().ToString("N"))
            New-Item -ItemType Directory -Force -Path $tmpAppData | Out-Null
            $env:APPDATA = $tmpAppData
        }
        $spArgs = @{
            FilePath = $FilePath
            NoNewWindow = $true
            PassThru = $true
            RedirectStandardOutput = $tmpOut
            RedirectStandardError = $tmpErr
        }
        if ($Arguments.Count -gt 0) {
            $spArgs["ArgumentList"] = $Arguments
        }
        if ($WorkingDirectory) {
            $spArgs["WorkingDirectory"] = $WorkingDirectory
        }
        $p = Start-Process @spArgs
        # PowerShell 5.1 requirement: cache Handle before WaitForExit so ExitCode is populated reliably.
        $null = $p.Handle
        $timeoutMs = [Math]::Max(1000, $TimeoutSeconds * 1000)
        $finished = $p.WaitForExit($timeoutMs)
        if (-not $finished) {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
            $res.timed_out = $true
            $res.exit_code = 124
        } else {
            $p.WaitForExit()
            $res.exit_code = [int]$p.ExitCode
        }
        $outText = Get-Content -Path $tmpOut -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        $errText = Get-Content -Path $tmpErr -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        $combined = (($outText | Out-String).Trim() + "`n" + ($errText | Out-String).Trim()).Trim()
        if ($LogFile) {
            Write-Utf8NoBom -Path $LogFile -Text $combined
        }
        $res.text = $combined
    } finally {
        if ($IsolateAppData) {
            $env:APPDATA = $prevAppData
            if ($tmpAppData -and (Test-Path $tmpAppData)) {
                Remove-Item -LiteralPath $tmpAppData -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        Remove-Item -LiteralPath $tmpOut, $tmpErr -Force -ErrorAction SilentlyContinue
    }
    return $res
}

function Invoke-LogParser {
    param(
        [string]$PythonExe,
        [string[]]$LogFiles,
        [string]$JsonOut
    )
    $parserScript = Join-Path $GatesDir "godot_log_parser.py"
    $argsList = @($parserScript) + $LogFiles + @("--json", $JsonOut, "--quiet")
    $p = Invoke-BoundedProcess -FilePath $PythonExe -Arguments $argsList -TimeoutSeconds 60 -LogFile ($JsonOut + ".stderr.log")
    $parsed = $null
    if (Test-Path $JsonOut) {
        try {
            $parsed = Get-Content -Path $JsonOut -Raw -Encoding UTF8 | ConvertFrom-Json
        } catch {
            $parsed = $null
        }
    }
    return @{
        ok = ($p.exit_code -eq 0 -and $null -ne $parsed -and [bool]$parsed.ok)
        rc = $p.exit_code
        summary = $parsed
    }
}

$PythonExe = Find-PythonExe
$GodotBins = Find-GodotBinaries
$GodotConsole = $GodotBins.console
$GodotGui = $GodotBins.gui
$FfmpegExe = Find-FfmpegExe

$HeadSha = (& git -C $RepoRoot rev-parse HEAD 2>$null | Out-String).Trim()
if (-not $HeadSha) { $HeadSha = "UNKNOWN" }
$Branch = (& git -C $RepoRoot rev-parse --abbrev-ref HEAD 2>$null | Out-String).Trim()
if (-not $Branch) { $Branch = "UNKNOWN" }
$TsUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

$Gates = [ordered]@{}
$FailedGates = @()

# =========================================================================
# G0_HYGIENE
# =========================================================================
$g0Log = Join-Path $LogsDir "g0_hygiene.log"
$g0Issues = @()
$g0Warnings = @()

$deletedStatus = @(& git -C $RepoRoot status --porcelain 2>$null | Where-Object { $_ -match '^\s*D' -or $_ -match '^D' })
$forbiddenPrefixes = @("game/assets/scenes/scene_0", "game/default_bus_layout.tres", "game/project.godot")
foreach ($line in $deletedStatus) {
    $norm = ($line -replace '^[ A-Z\?]{1,2}\s+', '').Trim() -replace '\\', '/'
    foreach ($fp in $forbiddenPrefixes) {
        if ($norm.StartsWith($fp)) {
            $g0Issues += "forbidden_asset_deleted: $norm"
        }
    }
}
$dirtyCount = @(& git -C $RepoRoot status --porcelain 2>$null | Where-Object { $_ -and $_.Trim() -ne "" }).Count

$cgpScript = Join-Path $GatesDir "check_godot_project.py"
$cgpJson = Join-Path $LogsDir "g0_check_godot_project.json"
$cgpErrCount = -1
$cgpWarnCount = -1
if ($PythonExe -and (Test-Path $cgpScript)) {
    $cgp = Invoke-BoundedProcess -FilePath $PythonExe -Arguments @($cgpScript, $ProjAbs, "--json", "--max-issues", "100") -TimeoutSeconds 60 -LogFile $cgpJson
    try {
        $cgpObj = Get-Content -Path $cgpJson -Raw -Encoding UTF8 | ConvertFrom-Json
        $cgpErrCount = [int]$cgpObj.error_count
        $cgpWarnCount = [int]$cgpObj.warning_count
        if ($cgpErrCount -gt 0) {
            $g0Issues += "check_godot_project errors=$cgpErrCount"
        }
        if ($cgpWarnCount -gt 0) {
            $g0Warnings += "check_godot_project warnings=$cgpWarnCount"
        }
    } catch {
        $g0Issues += "check_godot_project JSON parse failed (rc=$($cgp.exit_code))"
    }
} else {
    $g0Issues += "python or check_godot_project.py unavailable"
}

$g0Status = if ($g0Issues.Count -eq 0) { "PASS" } else { "REJECT" }
$g0Body = @(
    "branch=$Branch head=$HeadSha dirty_entries=$dirtyCount",
    "check_godot_project errors=$cgpErrCount warnings=$cgpWarnCount",
    "issues=" + ($g0Issues -join "; "),
    "warnings=" + ($g0Warnings -join "; ")
) -join "`n"
Write-Utf8NoBom -Path $g0Log -Text $g0Body
$Gates["G0_HYGIENE"] = [ordered]@{
    status = $g0Status
    summary = "errors=$cgpErrCount, warnings=$cgpWarnCount, dirty=$dirtyCount, issues=$($g0Issues.Count)"
    issues = $g0Issues
    warnings = $g0Warnings
    log = "logs/g0_hygiene.log"
}
if ($g0Status -eq "REJECT") { $FailedGates += "G0_HYGIENE" }

# =========================================================================
# G1_IMPORT_COMPILE
# =========================================================================
if (-not $GodotConsole -or -not (Test-Path $GodotConsole) -or -not $PythonExe) {
    $Gates["G1_IMPORT_COMPILE"] = [ordered]@{
        status = "REJECT"
        summary = "Missing Godot console binary or Python (godot_console='$GodotConsole')"
        log = ""
    }
    $FailedGates += "G1_IMPORT_COMPILE"
} else {
    $g1ImportLog = Join-Path $LogsDir "g1_import.log"
    $g1CompileLog = Join-Path $LogsDir "g1_compile.log"
    $g1BusesLog = Join-Path $LogsDir "g1_audio_buses.log"
    $compileScript = Join-Path $GatesDir "check_scripts_compile.gd"
    $busesScript = Join-Path $GatesDir "check_audio_buses.gd"

    $rImport = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjAbs, "--import") -TimeoutSeconds $TimeoutSec -LogFile $g1ImportLog -IsolateAppData
    $rCompile = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjAbs, "--script", $compileScript) -TimeoutSeconds $TimeoutSec -LogFile $g1CompileLog -IsolateAppData
    $rBuses = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--path", $ProjAbs, "--script", $busesScript) -TimeoutSeconds $TimeoutSec -LogFile $g1BusesLog -IsolateAppData

    $g1ParseJson = Join-Path $LogsDir "g1_log_parse.json"
    $lp1 = Invoke-LogParser -PythonExe $PythonExe -LogFiles @($g1ImportLog, $g1CompileLog, $g1BusesLog) -JsonOut $g1ParseJson

    $g1Ok = ($rImport.exit_code -eq 0) -and ($rCompile.exit_code -eq 0) -and ($rBuses.exit_code -eq 0) -and $lp1.ok
    $g1Status = if ($g1Ok) { "PASS" } else { "REJECT" }
    $g1Fatal = if ($lp1.summary) { [int]$lp1.summary.total_fatal } else { -1 }
    $Gates["G1_IMPORT_COMPILE"] = [ordered]@{
        status = $g1Status
        summary = "import_rc=$($rImport.exit_code), compile_rc=$($rCompile.exit_code), buses_rc=$($rBuses.exit_code), fatal_logs=$g1Fatal"
        log_parse = "logs/g1_log_parse.json"
        logs = @("logs/g1_import.log", "logs/g1_compile.log", "logs/g1_audio_buses.log")
    }
    if ($g1Status -eq "REJECT") { $FailedGates += "G1_IMPORT_COMPILE" }
}

# =========================================================================
# G2_HEADLESS_TESTS
# =========================================================================
$resolvedTests = @()
if ($TestScenes -and $TestScenes.Count -gt 0) {
    $resolvedTests = $TestScenes
} elseif ($Mode -eq "fusion") {
    foreach ($sub in @("tests/fusion", "tests/prototype_d")) {
        $dir = Join-Path $ProjAbs ($sub -replace '/', '\')
        if (Test-Path $dir) {
            Get-ChildItem -Path $dir -Filter "test_*.gd" -File -ErrorAction SilentlyContinue |
                Sort-Object Name | ForEach-Object {
                    $rel = ($_.FullName.Substring($ProjAbs.Length + 1)) -replace '\\', '/'
                    $resolvedTests += "res://$rel"
                }
        }
    }
} else {
    $pdDir = Join-Path $ProjAbs "tests\prototype_d"
    if (Test-Path $pdDir) {
        Get-ChildItem -Path $pdDir -Filter "test_*.gd" -File -ErrorAction SilentlyContinue |
            Sort-Object Name | ForEach-Object {
                $rel = ($_.FullName.Substring($ProjAbs.Length + 1)) -replace '\\', '/'
                $resolvedTests += "res://$rel"
            }
    }
}

$g2Details = @()
$g2Logs = @()
$g2Passed = 0
$g2Failed = 0
$g2FrameStatsSummary = "NOT_RUN"

if (-not $GodotConsole -or -not (Test-Path $GodotConsole) -or -not $PythonExe) {
    $Gates["G2_HEADLESS_TESTS"] = [ordered]@{
        status = "REJECT"
        summary = "Missing Godot console binary or Python"
    }
    $FailedGates += "G2_HEADLESS_TESTS"
} else {
    foreach ($t in $resolvedTests) {
        $safe = ($t -replace '^res://', '') -replace '[/\\:\.]', '_'
        $logFile = Join-Path $LogsDir "g2_$safe.log"
        $g2Logs += $logFile
        if ($t.EndsWith(".tscn")) {
            $tArgs = @("--headless", "--audio-driver", "Dummy", "--path", $ProjAbs, "--quit-after", "10", $t)
        } else {
            $tArgs = @("--headless", "--audio-driver", "Dummy", "--path", $ProjAbs, "--script", $t)
        }
        $r = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments $tArgs -TimeoutSeconds $TimeoutSec -LogFile $logFile -IsolateAppData
        $lpFile = Join-Path $LogsDir "g2_${safe}_parse.json"
        $lp = Invoke-LogParser -PythonExe $PythonExe -LogFiles @($logFile) -JsonOut $lpFile
        $ok = ($r.exit_code -eq 0 -and -not $r.timed_out -and $lp.ok)
        if ($ok) { $g2Passed++ } else { $g2Failed++ }
        $g2Details += [ordered]@{
            target = $t
            status = if ($ok) { "PASS" } else { "REJECT" }
            rc = $r.exit_code
            timed_out = $r.timed_out
            fatal_logs = if ($lp.summary) { [int]$lp.summary.total_fatal } else { -1 }
            log = "logs/g2_$safe.log"
        }
    }

    # Frame stats check (p95 budget) on main scene when project.godot defines one
    $frameStatsScript = Join-Path $GatesDir "frame_stats.gd"
    $pgText = Get-Content -Path (Join-Path $ProjAbs "project.godot") -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    $mainSceneMatch = [regex]::Match($pgText, 'run/main_scene\s*=\s*"(res://[^"]+)"')
    if ((Test-Path $frameStatsScript) -and $mainSceneMatch.Success) {
        $mainScene = $mainSceneMatch.Groups[1].Value
        $fsLog = Join-Path $LogsDir "g2_frame_stats.log"
        $fsBudget = "33.33"
        $fs = Invoke-BoundedProcess -FilePath $GodotConsole -Arguments @("--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", $ProjAbs, "--script", $frameStatsScript, "--", $mainScene, "120", $fsBudget) -TimeoutSeconds $TimeoutSec -LogFile $fsLog -IsolateAppData
        $fsLine = ($fs.text -split "`n" | Where-Object { $_ -match "^FRAME " } | Select-Object -First 1)
        if ($fs.exit_code -eq 0 -and -not $fs.timed_out) {
            $g2FrameStatsSummary = if ($fsLine) { "PASS ($fsLine)" } else { "PASS" }
        } else {
            $g2FrameStatsSummary = "REJECT (rc=$($fs.exit_code) $fsLine)"
            $g2Failed++
        }
        $g2Details += [ordered]@{
            target = "frame_stats:$mainScene"
            status = if ($fs.exit_code -eq 0 -and -not $fs.timed_out) { "PASS" } else { "REJECT" }
            rc = $fs.exit_code
            summary = $g2FrameStatsSummary
            log = "logs/g2_frame_stats.log"
        }
    }

    if ($g2Details.Count -eq 0) {
        $Gates["G2_HEADLESS_TESTS"] = [ordered]@{
            status = "NOT_RUN"
            summary = "No test scenes/scripts discovered"
            tests = @()
        }
    } else {
        $g2Status = if ($g2Failed -eq 0) { "PASS" } else { "REJECT" }
        $Gates["G2_HEADLESS_TESTS"] = [ordered]@{
            status = $g2Status
            summary = "passed=$g2Passed, failed=$g2Failed, frame_stats=$g2FrameStatsSummary"
            tests = $g2Details
        }
        if ($g2Status -eq "REJECT") { $FailedGates += "G2_HEADLESS_TESTS" }
    }
}

# =========================================================================
# G3_REAL_PLAYTEST
# =========================================================================
$TelemetryPath = Join-Path $CapDir "playtest_telemetry.json"
$playtestAbs = ""
if ($PlaytestScript) {
    if ($PlaytestScript.StartsWith("res://")) {
        $playtestAbs = Join-Path $ProjAbs (($PlaytestScript.Substring(6)) -replace '/', '\')
    } elseif ([System.IO.Path]::IsPathRooted($PlaytestScript)) {
        $playtestAbs = $PlaytestScript
    } else {
        $playtestAbs = Join-Path $RepoRoot $PlaytestScript
    }
}

if (-not $PlaytestScript) {
    $Gates["G3_REAL_PLAYTEST"] = [ordered]@{
        status = "NOT_RUN"
        summary = "No -PlaytestScript provided"
    }
} elseif (-not (Test-Path $playtestAbs)) {
    $Gates["G3_REAL_PLAYTEST"] = [ordered]@{
        status = "REJECT"
        summary = "Playtest script not found: $PlaytestScript"
    }
    $FailedGates += "G3_REAL_PLAYTEST"
} elseif (-not $GodotGui -or -not (Test-Path $GodotGui) -or -not $PythonExe) {
    $Gates["G3_REAL_PLAYTEST"] = [ordered]@{
        status = "REJECT"
        summary = "Missing Godot GUI binary or Python (godot_gui='$GodotGui')"
    }
    $FailedGates += "G3_REAL_PLAYTEST"
} else {
    $g3Log = Join-Path $LogsDir "g3_playtest.log"
    $g3ParseJson = Join-Path $LogsDir "g3_log_parse.json"
    $scriptArg = if ($PlaytestScript.StartsWith("res://")) { $PlaytestScript } else { $playtestAbs }
    $g3Args = @("--path", $ProjAbs, "--script", $scriptArg, "--", "--out-dir=$CapDir")
    $rPlay = Invoke-BoundedProcess -FilePath $GodotGui -Arguments $g3Args -TimeoutSeconds $TimeoutSec -LogFile $g3Log -IsolateAppData
    $lp3 = Invoke-LogParser -PythonExe $PythonExe -LogFiles @($g3Log) -JsonOut $g3ParseJson

    $telemetryOk = $false
    $inputMode = ""
    if (Test-Path $TelemetryPath) {
        try {
            $tel = Get-Content -Path $TelemetryPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $inputMode = [string]$tel.input_mode
            $telemetryOk = ($inputMode -eq "real_events")
        } catch {
            $telemetryOk = $false
        }
    }

    $artScript = Join-Path $GatesDir "build_playtest_artifacts.py"
    $artArgs = @($artScript, "--capture-dir", $CapDir, "--out-dir", $CapDir, "--motion-strips")
    if ($BaselineDir -and (Test-Path $BaselineDir)) {
        $artArgs += @("--baseline-dir", $BaselineDir)
    }
    if (-not $SkipVideo) {
        $framesDir = Join-Path $CapDir "frames"
        if (-not (Test-Path $framesDir)) { $framesDir = $CapDir }
        $artArgs += @("--frames-dir", $framesDir, "--cleanup-frames")
        if ($FfmpegExe) { $artArgs += @("--ffmpeg", $FfmpegExe) }
    }
    $g3ArtLog = Join-Path $LogsDir "g3_artifacts.log"
    $rArt = Invoke-BoundedProcess -FilePath $PythonExe -Arguments $artArgs -TimeoutSeconds 180 -LogFile $g3ArtLog

    $g3Ok = ($rPlay.exit_code -eq 0 -and -not $rPlay.timed_out -and $lp3.ok -and $telemetryOk -and $rArt.exit_code -eq 0)
    $g3Status = if ($g3Ok) { "PASS" } else { "REJECT" }
    $Gates["G3_REAL_PLAYTEST"] = [ordered]@{
        status = $g3Status
        summary = "play_rc=$($rPlay.exit_code), log_ok=$($lp3.ok), telemetry_ok=$telemetryOk (input_mode='$inputMode'), artifacts_rc=$($rArt.exit_code)"
        log = "logs/g3_playtest.log"
        log_parse = "logs/g3_log_parse.json"
        artifacts_log = "logs/g3_artifacts.log"
    }
    if ($g3Status -eq "REJECT") { $FailedGates += "G3_REAL_PLAYTEST" }
}

# =========================================================================
# G4_VISUAL_AUDIT
# =========================================================================
$capPngs = @(Get-ChildItem -Path $CapDir -Filter "*.png" -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notmatch '^(strip_|ab_sheet|compare_sheet|contact_sheet|frame_\d+\.png$)' })
if ($capPngs.Count -eq 0) {
    $Gates["G4_VISUAL_AUDIT"] = [ordered]@{
        status = "NOT_RUN"
        summary = "No captured PNGs in $CapDir"
    }
} elseif (-not $PythonExe) {
    $Gates["G4_VISUAL_AUDIT"] = [ordered]@{
        status = "REJECT"
        summary = "Python unavailable for visual audit"
    }
    $FailedGates += "G4_VISUAL_AUDIT"
} else {
    $auditOut = Join-Path $CapDir "visual_audit.json"
    $g4Log = Join-Path $LogsDir "g4_visual_audit.log"
    $artScript = Join-Path $GatesDir "build_playtest_artifacts.py"
    $g4Args = @($artScript, "--capture-dir", $CapDir, "--out-dir", $CapDir, "--audit", "--audit-out", $auditOut)
    if ($BaselineDir -and (Test-Path $BaselineDir)) {
        $g4Args += @("--baseline-dir", $BaselineDir)
    }
    $rG4 = Invoke-BoundedProcess -FilePath $PythonExe -Arguments $g4Args -TimeoutSeconds 120 -LogFile $g4Log
    $g4Status = if ($rG4.exit_code -eq 0 -and (Test-Path $auditOut)) { "PASS" } else { "REJECT" }
    $Gates["G4_VISUAL_AUDIT"] = [ordered]@{
        status = $g4Status
        summary = "rc=$($rG4.exit_code), pngs=$($capPngs.Count), report=captures/visual_audit.json"
        audit_json = "captures/visual_audit.json"
        log = "logs/g4_visual_audit.log"
    }
    if ($g4Status -eq "REJECT") { $FailedGates += "G4_VISUAL_AUDIT" }
}

# =========================================================================
# G7_FLOW_ART_INTEGRITY
# =========================================================================
$g7Script = Join-Path $GatesDir "check_fusion_integrity.py"
$g7Out = Join-Path $BuildAbs "fusion_integrity.json"
$g7Log = Join-Path $LogsDir "g7_fusion_integrity.log"
if (-not $PythonExe -or -not (Test-Path $g7Script)) {
    $Gates["G7_FLOW_ART_INTEGRITY"] = [ordered]@{
        status = "REJECT"
        summary = "Missing Python or check_fusion_integrity.py"
    }
    $FailedGates += "G7_FLOW_ART_INTEGRITY"
} else {
    $g7Args = @(
        $g7Script,
        "--project-dir", $ProjAbs,
        "--mode", $Mode,
        "--min-acts", [string]$MinActs,
        "--min-interactions", [string]$MinInteractions,
        "--min-verbs", [string]$MinVerbs,
        "--min-plates", [string]$MinPlates,
        "--out", $g7Out
    )
    if (Test-Path $TelemetryPath) {
        $g7Args += @("--telemetry", $TelemetryPath)
    } elseif ($Mode -eq "fusion") {
        $Gates["G7_FLOW_ART_INTEGRITY"] = [ordered]@{
            status = "REJECT"
            summary = "mode=fusion requires playtest_telemetry.json but it is missing"
        }
        $FailedGates += "G7_FLOW_ART_INTEGRITY"
    }
    if ($Gates.Contains("G7_FLOW_ART_INTEGRITY")) {
        $rG7 = @{ exit_code = 1 }
    } else {
        if ($RequireHeartGrowth) { $g7Args += "--require-heart-growth" }
        if ($RequireAudioSignal) { $g7Args += "--require-audio-signal" }
        if ($AudioDummyOk) { $g7Args += "--audio-dummy-ok" }
        $rG7 = Invoke-BoundedProcess -FilePath $PythonExe -Arguments $g7Args -TimeoutSeconds 60 -LogFile $g7Log
        $g7Status = if ($rG7.exit_code -eq 0) { "PASS" } else { "REJECT" }
        $Gates["G7_FLOW_ART_INTEGRITY"] = [ordered]@{
            status = $g7Status
            summary = "rc=$($rG7.exit_code), mode=$Mode, report=fusion_integrity.json"
            report_json = "fusion_integrity.json"
            log = "logs/g7_fusion_integrity.log"
        }
        if ($g7Status -eq "REJECT") { $FailedGates += "G7_FLOW_ART_INTEGRITY" }
    }
}

# =========================================================================
# SHA-256 PNG manifest + overall report
# =========================================================================
$pngManifest = [ordered]@{}
Get-ChildItem -Path $CapDir -Filter "*.png" -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
    $pngManifest[$_.Name] = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash.ToLower()
}

$hasReject = $false
$hasNotRun = $false
foreach ($k in $Gates.Keys) {
    $st = $Gates[$k].status
    if ($st -eq "REJECT") { $hasReject = $true }
    elseif ($st -eq "NOT_RUN") { $hasNotRun = $true }
}
$overallStatus = if ($hasReject) { "REJECT" } elseif ($hasNotRun) { "NOT_RUN" } else { "PASS" }

$reportObj = [ordered]@{
    schema = "swarm_v3.gates.v1"
    timestamp_utc = $TsUtc
    mode = $Mode
    branch = $Branch
    git_head_sha = $HeadSha
    overall_status = $overallStatus
    failed_gates = $FailedGates
    tools = [ordered]@{
        python = $PythonExe
        godot_console = $GodotConsole
        godot_gui = $GodotGui
        ffmpeg = $FfmpegExe
    }
    gates = $Gates
    png_manifest_sha256 = $pngManifest
}

$reportJson = ($reportObj | ConvertTo-Json -Depth 10) + "`n"
Write-Utf8NoBom -Path $ReportPath -Text $reportJson

Write-Output "=== SWARM V3 GATE REPORT ($overallStatus) mode=$Mode head=$HeadSha ==="
foreach ($k in $Gates.Keys) {
    Write-Output ("  [{0,-7}] {1,-22} {2}" -f $Gates[$k].status, $k, $Gates[$k].summary)
}
Write-Output "Report: $ReportPath"

if ($hasReject) {
    exit 1
}
exit 0
