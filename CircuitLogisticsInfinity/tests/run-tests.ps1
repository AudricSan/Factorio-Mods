# Automated test bench for circuit-logistics-infinity (PowerShell 7).
#
# Runs Factorio headless in --benchmark mode with a private write-data folder, so the
# player's own game (and %APPDATA%/Factorio) are never touched and the lock file does not clash.
#
#   pwsh -File tests/run-tests.ps1                # full run (all base mods)
#   pwsh -File tests/run-tests.ps1 -NoQuality     # quality, space-age, elevated-rails, recycler disabled
#   pwsh -File tests/run-tests.ps1 -Keep          # keep the temp folder (logs, map, save)
#
# Exit code 0 only if: both runs exit 0, no FAIL, no script error, every expected scenario
# ended, the PASS count matches the END line, and the reload run (save check) executed.
param(
  [switch]$NoQuality,
  [switch]$Keep,
  [int]$Ticks = 1800,
  [int]$ReloadTicks = 200,
  [string]$Factorio = 'C:/Program Files (x86)/Steam/steamapps/common/Factorio/bin/x64/factorio.exe'
)

$ErrorActionPreference = 'Stop'
$testsDir = $PSScriptRoot
$modDir = Split-Path $testsDir -Parent
$utf8 = [System.Text.UTF8Encoding]::new($false)

if (-not (Test-Path $Factorio)) { throw "Factorio executable not found: $Factorio" }

$variant = if ($NoQuality) { 'noquality' } else { 'full' }
$tmp = Join-Path $env:TEMP ("cli-tests-$variant-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$wd = Join-Path $tmp 'wd'
$mods = Join-Path $tmp 'mods'
New-Item -ItemType Directory -Force -Path $wd, $mods | Out-Null

function Fwd([string]$p) { $p -replace '\\', '/' }

# Mod copies (only the runtime files, not docs and tests).
$info = Get-Content (Join-Path $modDir 'info.json') -Raw | ConvertFrom-Json
$target = Join-Path $mods ("$($info.name)_$($info.version)")
New-Item -ItemType Directory -Force -Path $target | Out-Null
foreach ($item in 'info.json', 'settings.lua', 'control.lua', 'changelog.txt', 'scripts', 'locale') {
  Copy-Item (Join-Path $modDir $item) $target -Recurse -Force
}
$testInfo = Get-Content (Join-Path $testsDir 'cli-tests/info.json') -Raw | ConvertFrom-Json
Copy-Item (Join-Path $testsDir 'cli-tests') (Join-Path $mods ("$($testInfo.name)_$($testInfo.version)")) -Recurse -Force

# config.ini and mod-list.json: UTF-8 without BOM.
$config = "[path]`nread-data=__PATH__executable__/../../data`nwrite-data=$(Fwd $wd)`n"
[System.IO.File]::WriteAllText((Join-Path $tmp 'config.ini'), $config, $utf8)

$enable = [ordered]@{ base = $true; 'elevated-rails' = -not $NoQuality; quality = -not $NoQuality
                      recycler = -not $NoQuality; 'space-age' = -not $NoQuality }
$enable[$info.name] = $true
$enable[$testInfo.name] = $true
$list = @{ mods = @($enable.GetEnumerator() | ForEach-Object { @{ name = $_.Key; enabled = $_.Value } }) }
[System.IO.File]::WriteAllText((Join-Path $mods 'mod-list.json'), ($list | ConvertTo-Json -Depth 4), $utf8)

function Invoke-Factorio([string]$label, [string[]]$extra) {
  $argList = @('-c', (Join-Path $tmp 'config.ini'), '--mod-directory', $mods) + $extra
  Write-Host "[$label] factorio $($extra -join ' ')"
  $p = Start-Process -FilePath $Factorio -ArgumentList ($argList | ForEach-Object { '"' + $_ + '"' }) `
        -NoNewWindow -Wait -PassThru -RedirectStandardOutput (Join-Path $tmp "$label.stdout.txt") `
        -RedirectStandardError (Join-Path $tmp "$label.stderr.txt")
  $log = Join-Path $wd 'factorio-current.log'
  $copy = Join-Path $tmp "$label.log"
  if (Test-Path $log) { Copy-Item $log $copy -Force }
  [pscustomobject]@{ Label = $label; ExitCode = $p.ExitCode; Log = $copy }
}

$failures = New-Object System.Collections.Generic.List[string]
$notRun = New-Object System.Collections.Generic.List[string]

function Read-Results($run, [string]$expectRun) {
  $lines = if (Test-Path $run.Log) { Get-Content $run.Log } else { @() }
  $res = $lines | Where-Object { $_ -match 'CLITEST (PASS|FAIL|SKIP) ' }
  $res | ForEach-Object { Write-Host ($_ -replace '^\s*[\d.]+\s+', '') }
  $pass = @($res | Where-Object { $_ -match 'CLITEST PASS ' }).Count
  $fail = @($res | Where-Object { $_ -match 'CLITEST FAIL ' }).Count
  $skip = @($res | Where-Object { $_ -match 'CLITEST SKIP ' }).Count
  $ends = @($lines | Where-Object { $_ -match 'CLITEST SCENARIO-END ' }).Count
  $endLine = $lines | Where-Object { $_ -match 'CLITEST END run=' } | Select-Object -Last 1
  $errs = @($lines | Where-Object { $_ -cmatch 'Error|stack traceback|attempt to' })
  if ($run.ExitCode -ne 0) { $failures.Add("[$($run.Label)] factorio exit code $($run.ExitCode)") }
  if ($fail -gt 0) { $failures.Add("[$($run.Label)] $fail FAIL line(s)") }
  if ($errs.Count -gt 0) { $errs | Select-Object -First 5 | ForEach-Object { Write-Host "SCRIPT ERROR: $_" }; $failures.Add("[$($run.Label)] script error lines present") }
  if (-not $endLine) {
    $failures.Add("[$($run.Label)] no 'CLITEST END' line (run cut short or crashed; $ends scenario(s) ended)")
  } elseif ($endLine -notmatch "run=$expectRun scenarios=(\d+) pass=(\d+) fail=(\d+) skip=(\d+)") {
    $failures.Add("[$($run.Label)] unexpected END line: $endLine")
  } else {
    $sc = [int]$Matches[1]
    if ($ends -ne $sc) { $failures.Add("[$($run.Label)] $ends scenario(s) ended, expected $sc") }
    if ([int]$Matches[2] -ne $pass) { $failures.Add("[$($run.Label)] PASS count $pass differs from END line $($Matches[2])") }
    if ($pass -eq 0) { $failures.Add("[$($run.Label)] zero PASS") }
  }
  Write-Host "[$($run.Label)] pass=$pass fail=$fail skip=$skip scenarios_ended=$ends exit=$($run.ExitCode)"
}

# 1. Create the map.
$map = Join-Path $tmp 'map.zip'
$create = Invoke-Factorio 'create' @('--create', $map)
if ($create.ExitCode -ne 0 -or -not (Test-Path $map)) {
  Get-Content $create.Log -Tail 30 | Write-Host
  throw "map creation failed (exit $($create.ExitCode)); logs in $tmp"
}

# 2. Run A: all scenarios, ends with an autosave request.
$runA = Invoke-Factorio 'runA' @('--benchmark', $map, '--benchmark-ticks', "$Ticks", '--disable-audio')
Read-Results $runA 'A'

# 3. Save step. game.auto_save does nothing in --benchmark (and --test-save): measured, no file is
#    written. game.server_save works on a headless multiplayer server, so a short server run
#    executes only the save scenario, then is stopped once the save is finished.
$saveName = 'cli-test'
$save = Join-Path $wd "saves/$saveName.zip"
$srvSettings = '{"name":"cli-tests","description":"","tags":[],"max_players":2,"visibility":{"public":false,"lan":false},"require_user_verification":false,"auto_pause":false,"autosave_interval":0,"only_admins_can_pause_the_game":true,"autosave_only_on_server":true,"game_password":"","allow_commands":"admins-only"}'
[System.IO.File]::WriteAllText((Join-Path $tmp 'server-settings.json'), $srvSettings, $utf8)
$srvArgs = @('-c', (Join-Path $tmp 'config.ini'), '--mod-directory', $mods, '--server-settings',
             (Join-Path $tmp 'server-settings.json'), '--port', '34999', '--start-server', $map)
Write-Host "[runS] factorio --start-server (save scenario only)"
$srv = Start-Process -FilePath $Factorio -ArgumentList ($srvArgs | ForEach-Object { '"' + $_ + '"' }) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $tmp 'runS.stdout.txt') `
        -RedirectStandardError (Join-Path $tmp 'runS.stderr.txt')
$liveLog = Join-Path $wd 'factorio-current.log'
function Read-Live([string]$path) {
  try {
    $fs = [System.IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    $sr = [System.IO.StreamReader]::new($fs)
    $t = $sr.ReadToEnd(); $sr.Dispose(); $fs.Dispose(); return $t
  } catch { return '' }
}
$deadline = (Get-Date).AddSeconds(120)
$saved = $false
while ((Get-Date) -lt $deadline -and -not $srv.HasExited) {
  Start-Sleep -Milliseconds 500
  $t = Read-Live $liveLog
  if ($t -match 'CLITEST END run=S' -and $t -match 'Saving finished' -and (Test-Path $save)) { $saved = $true; break }
}
if (-not $srv.HasExited) { Stop-Process -Id $srv.Id -Force; $srv.WaitForExit() }
Start-Sleep -Milliseconds 500
Copy-Item $liveLog (Join-Path $tmp 'runS.log') -Force
$runS = [pscustomobject]@{ Label = 'runS'; ExitCode = 0; Log = (Join-Path $tmp 'runS.log') }
Read-Results $runS 'S'

# 4. Run B: reload the save and check persistence (scenario 14).
if ($saved -and (Test-Path $save)) {
  Write-Host "save found: $save ($((Get-Item $save).Length) bytes)"
  $runB = Invoke-Factorio 'runB' @('--benchmark', $save, '--benchmark-ticks', "$ReloadTicks", '--disable-audio')
  Read-Results $runB 'B'
} else {
  $reason = "no save produced by game.server_save in the headless server run (timeout or no 'Saving finished')"
  $notRun.Add("scenario 14 (save and reload): NOT RUN - $reason")
  $failures.Add("scenario 14 not run: $reason")
}

Write-Host ''
Write-Host "variant=$variant temp=$tmp"
$notRun | ForEach-Object { Write-Host $_ }
if ($failures.Count -eq 0) {
  Write-Host 'RESULT: ALL PASS'
  if (-not $Keep) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  exit 0
}
Write-Host 'RESULT: FAILED'
$failures | ForEach-Object { Write-Host "  - $_" }
Write-Host "Logs kept in $tmp"
exit 1
