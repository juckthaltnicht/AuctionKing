<#
AuctionKing companion: brings the hourly prices of Forever AH (https://forever-ah.com) into the running game.
Nothing to sign up for and no key. It only reads from forever-ah.com, about one request a second, and only writes into
the folders AuctionKing_Live1 ... 12 of the game. Nothing is installed, nothing starts on its own. Ctrl+C or closing
the window ends it. Nothing about you, your characters or your account is sent.

  -Game    folder of the game, e.g. "D:\World of Warcraft\_forever_"   (found automatically if left out)
  -Houses  e.g. "eu:111,eu:117"   (left out: the auction houses AuctionKing knows from your characters)
  -AddOns  another folder to write to, for tests
  -Once    one round, then end
  -Test    port of a stand-in for the site on this PC, for tests
#>
param([string]$Game, [string]$Houses, [string]$AddOns, [switch]$Once, [int]$Test)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Site = 'https://forever-ah.com'; $PauseMs = 1100
if ($Test) { $Site = "http://127.0.0.1:$Test"; $PauseMs = 1 }
$Agent = 'AuctionKing-Companion/1.5 (+https://github.com/juckthaltnicht/AuctionKing)'
$Slots = 12
$Regions = @{ us = 1; kr = 2; eu = 3; tw = 4 }
# Rule set of the realm and faction -> number of the auction house, as in Core\Web.lua
$Known = @{ '14A' = 110; '14H' = 113; '14N' = 116; '15A' = 111; '15H' = 114; '15N' = 117; '16A' = 119; '16H' = 120; '16N' = 121; '18A' = 123; '18H' = 124; '18N' = 125 }

$de = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'de'
function Say([string]$english, [string]$german, [string]$color = 'Gray') {
  $text = $english; if ($de) { $text = $german }
  Write-Host ((Get-Date).ToString('HH:mm:ss') + '  ' + $text) -ForegroundColor $color
}
function Quit([string]$english, [string]$german) { Say $english $german 'Red'; exit 1 }

function Find-Game {
  $try = New-Object System.Collections.Generic.List[string]
  foreach ($p in @(Get-Process -Name 'Wow' -ErrorAction SilentlyContinue)) { try { $try.Add((Split-Path $p.Path)) } catch { } }
  foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft', 'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
    $v = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
    if ($v -and $v.InstallPath) { $try.Add($v.InstallPath); $try.Add((Join-Path $v.InstallPath '_forever_')); $try.Add((Join-Path (Split-Path $v.InstallPath.TrimEnd('\')) '_forever_')) }
  }
  foreach ($d in [IO.DriveInfo]::GetDrives()) {
    if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
    foreach ($s in '', 'Program Files (x86)\', 'Program Files\', 'Games\', 'Spiele\', 'Blizzard\', 'Battle.net\') { $try.Add($d.Name + $s + 'World of Warcraft\_forever_') }
  }
  foreach ($t in $try) { if ((Split-Path $t -Leaf) -eq '_forever_' -and (Test-Path -LiteralPath (Join-Path $t 'Interface\AddOns\AuctionKing\AuctionKing.toc'))) { return $t } }
}

function Get-Unix($value) { # a text in Windows PowerShell, a date in PowerShell 7
  if ($value -isnot [DateTime]) { $value = [DateTime]::Parse([string]$value, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal) }
  return [long][Math]::Floor(($value.ToUniversalTime() - [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).TotalSeconds)
}
function Get-Now { return Get-Unix ([DateTime]::UtcNow) }

# THE SOURCE: Forever AH, which reads the official Battle.net API of Blizzard once an hour
$Last = [Diagnostics.Stopwatch]::StartNew()
# The answer, or $null: not now. One request after the other, with the pause the site asks for.
function Get-Json([string]$path) {
  for ($i = 0; $i -lt 5; $i++) {
    $rest = $PauseMs - $script:Last.ElapsedMilliseconds
    if ($rest -gt 0) { Start-Sleep -Milliseconds $rest }
    $script:Last.Restart()
    $pause = 2 + 4 * $i
    try {
      $q = [Net.HttpWebRequest]::Create($Site + $path)
      $q.UserAgent = $Agent; $q.Accept = 'application/json'; $q.Timeout = 45000; $q.ReadWriteTimeout = 45000; $q.AllowAutoRedirect = $false
      $q.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
      $r = $q.GetResponse()
      try {
        if ([int]$r.StatusCode -ne 200) { throw "answer $([int]$r.StatusCode)" }
        $text = (New-Object IO.StreamReader($r.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd()
      } finally { $r.Dispose() }
      return ,(ConvertFrom-Json $text)
    } catch {
      $code = 0
      for ($e = $_.Exception; $e; $e = $e.InnerException) {
        if ($e -is [Net.WebException] -and $e.Response) {
          $code = [int]$e.Response.StatusCode
          $after = 0; if ([int]::TryParse([string]$e.Response.Headers['Retry-After'], [ref]$after)) { $pause = [Math]::Max($pause, [Math]::Min(120, $after)) }
          $e.Response.Dispose(); break
        }
      }
      if ($code -ge 400 -and $code -lt 500 -and $code -ne 429 -and $code -ne 408) { Say "Forever AH refused ($code): $path" "Forever AH hat abgelehnt ($code): $path" 'Yellow'; return $null }
    }
    if ($Test) { $pause = 0 }
    if ($i -lt 4) { Start-Sleep -Seconds $pause }
  }
  Say 'Forever AH does not answer at the moment.' 'Forever AH antwortet gerade nicht.' 'Yellow'
  return $null
}
function Get-Whole($value) { if ($null -eq $value) { return [long]0 }; $n = [double]$value; if ($n -gt 0 -and $n -lt 1e12) { return [long][Math]::Round($n) }; return [long]0 }

# All prices of one house: { at, built, text, count } or $null. Never half a list: everything missing would look sold
# out. What is there already is kept, so the next try goes on at the same place.
$Partial = @{}
function Get-Market([string]$k, [int]$key) {
  for ($round = 0; $round -lt 3; $round++) {
    $p = $Partial[$k]
    if (-not $p) { $p = @{ asOf = $null; page = 0; total = 0; rows = @{} }; $Partial[$k] = $p }
    $again = $false
    while ($true) {
      $j = Get-Json "/v1/houses/$key/market?limit=200&offset=$($p.page * 200)"
      if ($null -eq $j) { return $null }
      $asOf = Get-Unix $j.as_of
      if ($null -ne $p.asOf -and $p.asOf -ne $asOf) { $again = $true; break } # a new list came in between
      $p.asOf = $asOf; $p.total = [int]$j.total; $rows = @($j.rows)
      foreach ($r in $rows) {
        $id = Get-Whole $r.item.item_id; $c = $r.current; $s = $r.stats
        if ($id -lt 1 -or $id -ge 1000000) { continue }
        $min = [long]0; $market = [long]0; $count = [long]0; $ts = [long]0; $usual = [long]0; $sold = [long]0; $known = [long]0
        if ($c) { $min = Get-Whole $c.min_unit; $market = [Math]::Max($min, (Get-Whole $c.p10_unit)); $count = Get-Whole $c.quantity; $ts = Get-Unix $c.ts }
        if ($s) { $usual = Get-Whole $s.market_value; $sold = Get-Whole ([double]$s.sold_per_day * 10); $known = Get-Whole $s.days_seen }
        $p.rows[$id] = @($min, $market, $count, $ts, $usual, $sold, $known)
      }
      $p.page++
      if ($rows.Count -lt 200 -or $p.page * 200 -ge $p.total) { break }
      if ($p.page % 10 -eq 0) { Say "  $($p.rows.Count) of $($p.total) items" "  $($p.rows.Count) von $($p.total) Gegenständen" }
    }
    $Partial.Remove($k)
    if ($again) { continue }
    if ($p.rows.Count -eq 0 -or $p.rows.Count -lt $p.total * 0.99) { continue }
    # Every row says when Blizzard made its list: goods and gear are some minutes apart. The older of both counts, so
    # that a scan made in between stays. Rows from an earlier hour are not for sale any more.
    $at = $p.asOf; $listed = 0; $gone = 0
    foreach ($r in $p.rows.Values) { if ($r[0] -gt 0 -and $r[2] -gt 0) { if ($r[3] -lt $p.asOf - 1800) { $gone++ } else { $listed++; if ($r[3] -lt $at) { $at = $r[3] } } } }
    if ($listed -eq 0 -or $gone -gt $listed * 0.15) { Say 'Forever AH is still working on the new list.' 'Forever AH arbeitet noch an der neuen Liste.' 'Yellow'; return $null }
    $b = New-Object Text.StringBuilder
    foreach ($id in ($p.rows.Keys | Sort-Object)) {
      $r = $p.rows[$id]
      if ($r[0] -le 0 -or $r[2] -le 0 -or $r[3] -lt $p.asOf - 1800) { $r[0] = 0; $r[1] = 0; $r[2] = 0 }
      [void]$b.Append("${id}:$($r[0]):$($r[1]):$($r[2]):$($r[4]):$($r[5]):$($r[6]) `n")
    }
    $text = $b.ToString()
    if ($text -notmatch '\A[0-9: \n]+\z') { throw 'unexpected characters in the prices' }
    return @{ at = $at; built = (Get-Now); text = $text; count = $listed }
  }
  return $null
}

# Never half a file: written next to it, then exchanged.
function Write-File([string]$path, [string]$text) {
  $tmp = $path + '.tmp'
  [IO.File]::WriteAllText($tmp, $text, (New-Object Text.UTF8Encoding $false))
  if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp, $path, [NullString]::Value) } else { [IO.File]::Move($tmp, $path) }
}

$TocText = @'
## Interface: 16001, 16002
## Title: Auction|cfff5b83dKing|r Live @N@
## Notes: Written by the AuctionKing companion. New prices every hour, loaded by AuctionKing when needed. Source: Forever AH (forever-ah.com), Blizzard Battle.net API.
## Notes-deDE: Vom Begleitprogramm von AuctionKing geschrieben. Jede Stunde neue Preise, bei Bedarf von AuctionKing geladen. Quelle: Forever AH (forever-ah.com), Blizzard Battle.net API.
## Version: 1
## IconTexture: Interface\AddOns\AuctionKing\Media\logo.tga
## Dependencies: AuctionKing
## LoadOnDemand: 1

prices.lua
'@

# Every slot gets the newest prices; the game uses one after the other. Returns $true if a folder is new.
function Write-Slots($data) {
  $lua = "-- Written by the AuctionKing companion`nAuctionKingData = AuctionKingData or {}`n"
  foreach ($k in ($data.Keys | Sort-Object)) {
    $d = $data[$k]
    $lua += "if GetCurrentRegion() == $($d.region) then AuctionKingData[$($d.house)] = { at = $($d.at), built = $($d.built), live = true, text = [[`n$($d.text)]] } end`n"
  }
  $new = $false
  for ($i = 1; $i -le $Slots; $i++) {
    $dir = Join-Path $AddOns "AuctionKing_Live$i"
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir); $new = $true }
    Write-File (Join-Path $dir 'prices.lua') $lua
    $tocFile = Join-Path $dir "AuctionKing_Live$i.toc"; $text = $TocText.Replace('@N@', [string]$i).Replace("`r`n", "`n")
    if (-not [IO.File]::Exists($tocFile) -or [IO.File]::ReadAllText($tocFile) -ne $text) { Write-File $tocFile $text; $new = $true }
  }
  return $new
}

# What an earlier run has written, so it is not downloaded twice
function Read-Slots {
  $data = @{}
  $file = Join-Path $AddOns "AuctionKing_Live$Slots\prices.lua" # the last one written, so all others are at least as new
  if ([IO.File]::Exists($file)) {
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($file), 'if GetCurrentRegion\(\) == (\d) then AuctionKingData\[(\d+)\] = \{ at = (\d+), built = (\d+), live = true, text = \[\[\n([0-9: \n]+)\]\] \} end')) {
      $g = $m.Groups
      $data["$($g[1].Value):$($g[2].Value)"] = @{ region = [int]$g[1].Value; house = [int]$g[2].Value; at = [long]$g[3].Value; built = [long]$g[4].Value; text = $g[5].Value }
    }
  }
  return $data
}

# Which houses: "region:number", from the parameter or the saved data of AuctionKing (only the keys are read)
function Get-Wanted {
  $list = @{}
  if ($Houses) {
    foreach ($part in $Houses -split '[,; ]+') { if ($part -match '^(us|kr|eu|tw):(\d{1,5})$') { $list["$($Regions[$Matches[1]]):$([int]$Matches[2])"] = $true } elseif ($part) { Quit "Unknown house: $part (example: eu:111)" "Unbekanntes Haus: $part (Beispiel: eu:111)" } }
  } elseif ($Game) {
    foreach ($f in @(Get-ChildItem -Path (Join-Path $Game 'WTF\Account\*\SavedVariables\AuctionKing.lua') -ErrorAction SilentlyContinue)) {
      foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), '\["([1-4])-(\d+)-([AHN])"\]\s*=\s*\{')) {
        $id = $Known[$m.Groups[2].Value + $m.Groups[3].Value]
        if ($id) { $list["$($m.Groups[1].Value):$id"] = $true }
      }
    }
  }
  return $list
}

$one = New-Object Threading.Mutex($false, ("Local\AuctionKingCompanion" + $(if ($Test) { $Test })))
$mine = $false
try { $mine = $one.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { Quit 'The companion is already running.' 'Das Begleitprogramm läuft schon.' }
try {
  if (-not $Game -and -not $AddOns) { $Game = Find-Game }
  if ($Game -and (Test-Path -LiteralPath (Join-Path $Game '_forever_'))) { $Game = Join-Path $Game '_forever_' }
  if (-not $AddOns) {
    if (-not $Game) { Quit 'WoW Forever with AuctionKing was not found. Start again with -Game "D:\World of Warcraft\_forever_"' 'WoW Forever mit AuctionKing wurde nicht gefunden. Starte neu mit -Game "D:\World of Warcraft\_forever_"' }
    $AddOns = Join-Path $Game 'Interface\AddOns'
    if (-not (Test-Path -LiteralPath (Join-Path $AddOns 'AuctionKing\AuctionKing.toc'))) { Quit "AuctionKing is not installed in $AddOns" "AuctionKing ist nicht installiert in $AddOns" }
  } elseif (-not (Test-Path -LiteralPath $AddOns)) { Quit "No such folder: $AddOns" "Diesen Ordner gibt es nicht: $AddOns" }
  $AddOns = (Resolve-Path -LiteralPath $AddOns).ProviderPath
  Say "AuctionKing companion. Prices: Forever AH (forever-ah.com), data: Blizzard Battle.net API. Ctrl+C ends it." 'AuctionKing-Begleitprogramm. Preise: Forever AH (forever-ah.com), Daten: Blizzard Battle.net API. Strg+C beendet es.' 'Yellow'
  Say "Folder: $AddOns" "Ordner: $AddOns"
  $data = Read-Slots
  $failed = $false
  $start = $true # the folders are checked at every start
  while ($true) {
    $wait = 300
    try {
      $wanted = Get-Wanted
      if ($wanted.Count -eq 0) { Say 'No auction house known yet: log in once with AuctionKing and log out, or use -Houses eu:111' 'Noch kein Auktionshaus bekannt: einmal mit AuctionKing ein- und ausloggen, oder -Houses eu:111 angeben' 'Yellow' }
      else {
        $fresh = $false; $missing = 0; $next = [long]::MaxValue; $all = $null
        foreach ($k in @($data.Keys)) { if (-not $wanted.ContainsKey($k)) { $data.Remove($k) } }
        foreach ($k in @($wanted.Keys)) {
          # New prices come once an hour: before that there is nothing to ask for.
          if ($data.ContainsKey($k) -and (Get-Now) -lt $data[$k].at + 3600) { $next = [Math]::Min($next, $data[$k].at + 3600); continue }
          if ($null -eq $all) { $all = Get-Json '/v1/houses' }
          if ($null -eq $all) { $missing++; break }
          $number, $house = $k -split ':'
          $h = @($all | Where-Object { $Regions[[string]$_.region] -eq [int]$number -and $_.house_id -eq [int]$house })[0]
          if (-not $h) { Say "Forever AH does not know this house: $k" "Forever AH kennt dieses Haus nicht: $k" 'Yellow'; $missing++; continue }
          if ($data.ContainsKey($k) -and (Get-Unix $h.last_snapshot) -lt $data[$k].at + 1800) { $next = 0; continue } # the new list is not there yet
          Say "$($h.region):${house}: loading new prices, about a minute" "$($h.region):${house}: lade neue Preise, etwa eine Minute"
          $watch = [Diagnostics.Stopwatch]::StartNew()
          $m = Get-Market $k ([int]$h.house_key)
          if ($null -eq $m) { $missing++; continue }
          if ($data.ContainsKey($k) -and $m.at -le $data[$k].at) { $next = 0; continue }
          $m.region = [int]$number; $m.house = [int]$house
          $data[$k] = $m; $fresh = $true; $next = [Math]::Min($next, $m.at + 3600)
          $age = [Math]::Max(0, [Math]::Round(((Get-Now) - $m.at) / 60))
          Say "$($h.region):${house}: $($m.count) items, $age min old, loaded in $([Math]::Round($watch.Elapsed.TotalSeconds)) s" "$($h.region):${house}: $($m.count) Gegenstände, $age Min. alt, geladen in $([Math]::Round($watch.Elapsed.TotalSeconds)) s" 'Green'
        }
        if ($missing) { $failed = $true; Say 'Not everything could be loaded, trying again later.' 'Nicht alles konnte geladen werden, neuer Versuch später.' 'Yellow' }
        $lost = -not [IO.File]::Exists((Join-Path $AddOns "AuctionKing_Live$Slots\prices.lua"))
        if ($data.Count -and ($fresh -or $lost -or $start)) {
          $start = $false
          $new = Write-Slots $data
          Say 'Written for the game.' 'Für das Spiel gespeichert.' 'Green'
          if ($new -and @(Get-Process -Name 'Wow' -ErrorAction SilentlyContinue).Count) { Say 'First time: close the game completely and start it again once, so it knows the new folders.' 'Beim ersten Mal: das Spiel einmal ganz beenden und neu starten, damit es die neuen Ordner kennt.' 'Yellow' }
        }
        # Sleep until the next list is due, afterwards look every two minutes. A failed try is repeated soon.
        $wait = [Math]::Max(120, [Math]::Min(3600, $next - (Get-Now)))
        if ($missing) { $wait = 120 }
      }
    } catch {
      $failed = $true
      Say "Error: $($_.Exception.Message)" "Fehler: $($_.Exception.Message)" 'Red'
    }
    if ($Once) { if ($failed) { exit 1 }; break }
    $when = (Get-Date).AddSeconds($wait).ToString('HH:mm')
    Say "Next look at $when." "Nächster Blick um $when Uhr."
    Start-Sleep -Seconds $wait
  }
} finally { $one.ReleaseMutex(); $one.Dispose() }
