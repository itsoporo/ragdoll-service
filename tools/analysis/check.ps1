# Fast checks without Studio: compile + type-check every file under src/, then run the pure shared
# modules' selfTest() headlessly under plain luau. Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File tools/analysis/check.ps1          # gate
#   powershell -ExecutionPolicy Bypass -File tools/analysis/check.ps1 -Strict  # also list strict-mode errors (noisy, advisory)
# Exit code 0 = all clean. First run downloads the pinned tools (see the versions below).
param([switch]$Strict)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# One check at a time on this PC: many agents at once ran it out of memory. Released when the process exits.
$turn = New-Object System.Threading.Mutex($false, "Global\ragdoll-service-check")
try {
    if (-not $turn.WaitOne(0)) { Write-Host "waiting for another check to finish..."; $null = $turn.WaitOne() }
} catch [System.Threading.AbandonedMutexException] {}

$LuauLspTag = "1.71.0"  # keep in step with aftman.toml
$LuauTag = "0.751"      # luau-lang/luau; not in aftman.toml because its tags are not semver

$here = $PSScriptRoot
$root = (Resolve-Path "$here/../..").Path
$bin = Join-Path $here "bin"
$defs = Join-Path $here "globalTypes.d.luau"
$gen = Join-Path $here ".gen"
Set-Location $root

# Tools ------------------------------------------------------------------------
if (-not (Get-Command luau-lsp -ErrorAction SilentlyContinue)) {
    aftman install --no-trust-check
}
if (-not (Test-Path $defs)) {
    Write-Host "downloading globalTypes ($LuauLspTag)"
    Invoke-WebRequest "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$LuauLspTag/scripts/globalTypes.None.d.luau" -OutFile $defs
}
if (-not (Test-Path "$bin/luau.exe")) {
    Write-Host "downloading luau $LuauTag"
    New-Item -ItemType Directory -Force $bin | Out-Null
    $zip = Join-Path $bin "luau.zip"
    Invoke-WebRequest "https://github.com/luau-lang/luau/releases/download/$LuauTag/luau-windows.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath $bin -Force
    Remove-Item $zip
}

# Native tools write diagnostics to stderr; in Windows PowerShell 5.1 "Stop" would turn those into exceptions.
$ErrorActionPreference = "Continue"
$failed = @()
# The decor catalogue adds 100 modules. Absolute paths overflow the Windows
# command line in a worktree, so pass paths relative to the project root.
$files = Get-ChildItem src -Recurse -Include *.luau, *.lua | ForEach-Object { $_.FullName.Substring($root.Length + 1) }

# Check all copy, including server messages, data tables and every CSV column.
$specialDash = '[\u2012-\u2014\u2212]'
$copyFiles = $files + 'design/Localization.csv'
foreach ($hit in (Select-String -LiteralPath $copyFiles -Encoding UTF8 -Pattern $specialDash)) {
    # Keep quoted strings intact when removing trailing Luau comments.
    $line = $hit.Line
    if ($hit.Path -notlike '*.csv') {
        $line = $line -replace '("(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''|\x60(?:\\.|[^\x60\\])*\x60)|--.*$', '$1'
    }
    if ($line -match $specialDash) {
        Write-Host "  $($hit.Path):$($hit.LineNumber) use words or plain punctuation instead of a special dash"
        $failed += "player text"
    }
}

# 1. Compile (syntax) ----------------------------------------------------------
Write-Host "== compile ($($files.Count) files)"
$out = & "$bin/luau-compile.exe" --null @files 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Write-Host ($out.Trim())
    $failed += "compile"
} else { Write-Host "  ok" }

# 2. Type-check with Roblox types + Rojo sourcemap ------------------------------
Write-Host "== analyze"
rojo sourcemap default.project.json -o sourcemap.json | Out-Null
# Known false positives (inference limits on multi-assignment), matched by file + message so line moves don't matter.
$known = @(
    "Skin\.luau.*the function '(min|max)' expects to get a number as its 2nd argument, but is being given a nil",
    "Tools\.luau.*the function 'math\.min' expects to get a number as its 1st argument, but is being given a t1 & ~nil"
)
$lspArgs = @("analyze", "--definitions=@roblox=$defs", "--sourcemap=sourcemap.json", "src")
$lines = & luau-lsp @lspArgs 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match "^\w:\\|^[A-Za-z]:/|Error|Warning" -and $_ -notmatch "^\[(INFO|WARN)\]" }
$real = @()
foreach ($l in $lines) {
    $isKnown = $false
    foreach ($k in $known) { if ($l -match $k) { $isKnown = $true } }
    if (-not $isKnown) { $real += ($l -replace [regex]::Escape($root + "\"), "" -replace "^c:", "") }
}
if ($real.Count) {
    $real | ForEach-Object { Write-Host "  $_" }
    $failed += "analyze"
} else { Write-Host "  ok ($($lines.Count) known false positives ignored)" }

# Strict mode is mostly inference noise, but its missing-module / unknown-global errors are real crashes.
Write-Host "== requires and globals (strict pass)"
$rc = Join-Path $gen "strict.luaurc"
New-Item -ItemType Directory -Force $gen | Out-Null
'{"languageMode":"strict"}' | Set-Content $rc -Encoding ascii
$s = & luau-lsp analyze "--definitions=@roblox=$defs" --sourcemap=sourcemap.json "--base-luaurc=$rc" src 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match "Error:" } | ForEach-Object { $_ -replace "^.*\\src\\", "src\" -replace " \[game/[^\]]*\]", "" }
$hard = @($s | Where-Object { $_ -match "Unknown require|Unknown global" -and $_ -notmatch "unsupported path" })
if ($hard.Count) {
    $hard | ForEach-Object { Write-Host "  $_" }
    $failed += "requires"
} else { Write-Host "  ok" }
if ($Strict) {
    Write-Host "== strict (advisory, not gating)"
    $s | ForEach-Object { Write-Host "  $_" }
    Write-Host "  $($s.Count) strict errors"
}

# 3. Headless selfTests for pure shared modules ------------------------------------
Write-Host "== selftest"
New-Item -ItemType Directory -Force $gen | Out-Null
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("local SOURCES = {")
Get-ChildItem src/shared -Recurse -Include *.luau | ForEach-Object {
    $src = [IO.File]::ReadAllText($_.FullName)
    # Modules touching the DataModel (Net etc.) need Studio; meshes/ chunks are pure data. (server/ modules get fakes in selftest.luau.)
    # Comments don't count: "...the game." once skipped a whole module and failed 77 tests.
    if (($src -replace '--.*', '') -match "\bgame\b\s*[:.]|Instance\.new|\bworkspace\b" -and $_.FullName -notmatch "\\meshes\\") { return }
    $rel = $_.FullName.Substring($root.Length + 5) -replace "\\", "/" -replace "\.luau$", ""
    $eq = ""
    while ($src.Contains("]$eq]")) { $eq += "=" }
    [void]$sb.AppendLine("[`"$rel`"] = [$eq[$src]$eq],")
}
[void]$sb.AppendLine("}")
foreach ($m in "server/Save", "server/Purchases", "server/GiftShop", "server/PromoCodes", "server/Passes", "server/Gifts", "server/Meta", "server/PairGloves", "server/Cards", "server/AfterHours", "server/CrewGoal", "server/Vip", "server/Surprises", "server/Callers", "server/Daily", "server/Reactions", "server/NosePlugs", "server/Room", "server/Continue", "server/OwnerTools", "server/Rewind", "server/Boombox", "server/Shift", "server/Lobby", "client/World", "client/Kit", "client/ShopTiers", "client/Decor", "client/Seat", "client/Jewelry", "client/Upgrade", "client/Idle") {
    [void]$sb.AppendLine("local $((Split-Path $m -Leaf).ToUpper())_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/$m.luau") + "]==]")
}
[void]$sb.AppendLine("local STAFF_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/server/Staff.luau") + "]==]")
[void]$sb.AppendLine("local ANALYTICS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/server/Analytics.luau") + "]==]")
[void]$sb.AppendLine("local COUNTER_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Counter.luau") + "]==]")
[void]$sb.AppendLine("local PASSKEYS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/PassKeys.luau") + "]==]")
[void]$sb.AppendLine("local SCENERY_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Scenery.luau") + "]==]")
[void]$sb.AppendLine("local DECORVIEW_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/DecorView.luau") + "]==]")
[void]$sb.AppendLine("local DECORLIFE_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/DecorLife.luau") + "]==]")
[void]$sb.AppendLine("local MESHBUILDER_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/MeshBuilder.luau") + "]==]")
[void]$sb.AppendLine("local GAIT_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Gait.luau") + "]==]")
[void]$sb.AppendLine("local TOOLMODELS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/ToolModels.luau") + "]==]")
[void]$sb.AppendLine("local TOOLDEFS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/ToolDefs.luau") + "]==]")
[void]$sb.AppendLine("local GRIP_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Grip.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_REACTIONS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Reactions.luau") + "]==]")
[void]$sb.AppendLine("local GESTURE_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Gesture.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_SURPRISES_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Surprises.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_PHONECALL_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/surprises/Phone.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_CALLERS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Callers.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_SANDWICH_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Sandwich.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_GUM_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/surprises/Gum.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_PROPERTY_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/surprises/Property.luau") + "]==]")
[void]$sb.AppendLine("local SURPRISE_TESTS = [==[" + [IO.File]::ReadAllText("$here/surprises.luau") + "]==]")
[void]$sb.AppendLine("local PAD_SOURCES = {")
[void]$sb.AppendLine("HudStaff = [==[" + [IO.File]::ReadAllText("$root/src/client/HudStaff.luau") + "]==],")
[void]$sb.AppendLine("HudBuild = [==[" + [IO.File]::ReadAllText("$root/src/client/HudBuild.luau") + "]==],")
foreach ($m in "CashPrompt", "BuildCam", "HudReel", "HudGifts", "Input", "PadLayout", "PadFocus", "HudTools", "Station", "HudLobby", "HudBoombox", "HudBoards", "HudDaily", "HudNews", "HudTitle", "HudShop", "HudTour", "HudDay", "Grip", "HandInput", "Tools") {
    [void]$sb.AppendLine("$m = [==[" + [IO.File]::ReadAllText("$root/src/client/$m.luau") + "]==],")
}
foreach ($m in @{ Init = "init.client"; Surprises = "Surprises"; Gum = "surprises/Gum"; Property = "surprises/Property" }.GetEnumerator()) {
    [void]$sb.AppendLine("$($m.Key) = [==[" + [IO.File]::ReadAllText("$root/src/client/$($m.Value).luau") + "]==],")
}
[void]$sb.AppendLine("tests = [==[" + [IO.File]::ReadAllText("$here/controller.luau") + "`n" + [IO.File]::ReadAllText("$here/hand_traces.luau") + "]==] }")
[void]$sb.AppendLine("local HANDS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Hands.luau") + "]==]")
[void]$sb.AppendLine("local CLIENT_LOBBY_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Lobby.luau") + "]==]")
[void]$sb.AppendLine("local BROWS_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Brows.luau") + "]==]")
[void]$sb.AppendLine("local HAIR_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Hair.luau") + "]==]")
[void]$sb.AppendLine("local PUPPET_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Puppet.luau") + "]==]")
[void]$sb.AppendLine("local SKIN_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Skin.luau") + "]==]")
[void]$sb.AppendLine("local PORES_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Pores.luau") + "]==]")
[void]$sb.AppendLine("local NOSESTRIP_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/NoseStrip.luau") + "]==]")
[void]$sb.AppendLine("local MASKSHEET_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/MaskSheet.luau") + "]==]")
[void]$sb.AppendLine("local PORESTREAM_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/PoreStream.luau") + "]==]")
[void]$sb.AppendLine("local MUSIC_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Music.luau") + "]==]")
[void]$sb.AppendLine("local SERVICE_SOURCES = { Hands = HANDS_SOURCE, Reactions = CLIENT_REACTIONS_SOURCE,")
foreach ($m in "CustomerView", "Tools", "Sfx", "RewindView") {
    [void]$sb.AppendLine("$m = [==[" + [IO.File]::ReadAllText("$root/src/client/$m.luau") + "]==],")
}
[void]$sb.AppendLine("tests = [==[" + [IO.File]::ReadAllText("$here/service_feedback.luau") + "]==] }")
[void]$sb.AppendLine("local NAP_SOURCES = { Hands = HANDS_SOURCE, Sfx = SERVICE_SOURCES.Sfx, Input = PAD_SOURCES.Input,")
foreach ($m in "NapStage", "CameraRig", "Voice", "Fx") {
    [void]$sb.AppendLine("$m = [==[" + [IO.File]::ReadAllText("$root/src/client/$m.luau") + "]==],")
}
[void]$sb.AppendLine("tests = [==[" + [IO.File]::ReadAllText("$here/nap_stage.luau") + "]==] }")
[void]$sb.AppendLine("local VARIETY_SOURCE = [==[" + [IO.File]::ReadAllText("$root/src/client/Variety.luau") + "]==]")
[void]$sb.AppendLine("local FX_SOURCES = {")
foreach ($m in @{ Fx = "src/client/Fx"; FxRewind = "src/client/FxRewind"; FxData = "src/client/FxData"; FxArt = "src/shared/FxArt"; fakes = "tools/art/fx_fakes" }.GetEnumerator()) {
    [void]$sb.AppendLine("$($m.Key) = [==[" + [IO.File]::ReadAllText("$root/$($m.Value).luau") + "]==],")
}
# every kind of effect asked for anywhere on the client
$asked = Get-ChildItem src/client -Recurse -Include *.luau | ForEach-Object { [regex]::Matches([IO.File]::ReadAllText($_.FullName), '(?:Fx\.burst\(|Fx\.burst, |_burst\()"(\w+)"') } | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
[void]$sb.AppendLine("asked = { " + (($asked | ForEach-Object { "`"$_`"" }) -join ", ") + " } }")
[void]$sb.AppendLine("local HUDDATA_SOURCES = {")
Get-ChildItem src/client/HudData*.luau | ForEach-Object { [void]$sb.AppendLine("[==[" + [IO.File]::ReadAllText($_.FullName) + "]==],") }
[void]$sb.AppendLine("}")
[void]$sb.Append([IO.File]::ReadAllText("$here/selftest.luau"))
$runner = Join-Path $gen "selftest.gen.luau"
[IO.File]::WriteAllText($runner, $sb.ToString())
& "$bin/luau.exe" $runner
if ($LASTEXITCODE -ne 0) { $failed += "selftest" }

# 4. The supply truck: its arrival, and its counter with the closing card ----------------
Write-Host "== truck"
foreach ($t in "truck", "truck_shop") {
    & python "$here/$t.py"
    if ($LASTEXITCODE -ne 0) { $failed += $t }
}

Write-Host ""
if ($failed.Count) {
    Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "ALL CHECKS PASSED" -ForegroundColor Green
exit 0
