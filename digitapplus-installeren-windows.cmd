@echo off
rem Digitap+ - hulpprogramma "openen" installeren (Windows). Eenmalig, enkel voor
rem deze Windows-gebruiker, geen beheerdersrechten nodig. Wat het doet staat
rem hieronder leesbaar: het hulpprogramma (onderaan) naar %%LOCALAPPDATA%%\DigitapPlus
rem kopieren en aanmelden bij Chrome, Edge, Brave, Chromium en Ecosia (HKCU).
rem Verwijderen: die map wissen.
set "DTP_SELF=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$s = [IO.File]::ReadAllText($env:DTP_SELF); $a = $s.IndexOf('#' + '#DIGITAP-PS##'); $b = $s.IndexOf('#' + '#DIGITAP-HOST##'); & ([ScriptBlock]::Create($s.Substring($a, $b - $a)))"
echo.
pause
exit /b
##DIGITAP-PS##
$ErrorActionPreference = 'Stop'
try {
  $NAME = 'be.digitapplus.open'
  # Extensie-ID: uit de bestandsnaam ("... (<id>).cmd", zo zet Digitap+ het
  # in Downloads), anders de ID's van de winkels
  $ids = @()
  if ([IO.Path]::GetFileName($env:DTP_SELF) -match '\(([a-p]{32})\)') { $ids = @($Matches[1]) + $ids }
  $ids = @($ids | Where-Object { $_ } | Select-Object -Unique)
  if ($ids.Count -eq 0) {
    throw 'Geen extensie-ID gevonden. Download dit bestand via Digitap+: knop D+ in de balk > Hulpprogramma > Installeren.'
  }
  $self = [IO.File]::ReadAllText($env:DTP_SELF)
  $mark = '#' + '#DIGITAP-HOST##'
  $script = $self.Substring($self.IndexOf($mark) + $mark.Length).TrimStart("`r", "`n")
  $dest = Join-Path $env:LOCALAPPDATA 'DigitapPlus'
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  # met BOM: Windows PowerShell leest een .ps1 zonder BOM als ANSI
  [IO.File]::WriteAllText((Join-Path $dest 'digitap-open.ps1'), $script, (New-Object Text.UTF8Encoding $true))
  $bat = Join-Path $dest 'digitap-open.bat'
  [IO.File]::WriteAllText($bat, "@echo off`r`npowershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""%~dp0digitap-open.ps1""`r`n", [Text.Encoding]::ASCII)
  $manifest = Join-Path $dest "$NAME.json"
  $json = [ordered]@{
    name = $NAME
    description = 'Digitap+: projectbestanden uit de cachemap openen'
    path = $bat
    type = 'stdio'
    allowed_origins = @($ids | ForEach-Object { "chrome-extension://$_/" })
  } | ConvertTo-Json
  [IO.File]::WriteAllText($manifest, $json, (New-Object Text.UTF8Encoding $false))
  foreach ($browser in 'Google\Chrome', 'Microsoft\Edge', 'BraveSoftware\Brave-Browser', 'Chromium', 'EcosiaBrowser') {
    $key = "HKCU:\Software\$browser\NativeMessagingHosts\$NAME"
    New-Item -Path $key -Force | Out-Null
    Set-Item -Path $key -Value $manifest
  }
  Write-Host ''
  Write-Host 'Digitap+ hulpprogramma is geinstalleerd (versie 4).' -ForegroundColor Green
  Write-Host "Map: $dest"
  Write-Host 'Terug naar de leeromgeving: projectbestanden openen voortaan vanzelf.'
  Write-Host 'Dit installatiebestand mag je nu verwijderen.'
} catch {
  Write-Host ''
  Write-Host ('Installeren mislukt: ' + $_.Exception.Message) -ForegroundColor Red
}
##DIGITAP-HOST##
# ============================================================
# Digitap+ — hulpprogramma "openen" (native messaging host)
#   De extensie mag zelf geen bestand openen met After Effects & co.
#   Dit scriptje doet dat wel, maar enkel:
#     - voor bestanden in Downloads\Digitap+ cache\
#     - met een projectextensie (.aep, .prproj, .psd, …)
#   Daarna haalt het het venster van dat programma naar voren (zoals
#   alt-tab): eerst zodra het programma een venster heeft, en nog eens
#   zodra de titel de projectnaam draagt. Hoogstens 90 s.
#   Protocol: 4 bytes lengte + JSON op stdin/stdout.
#     { "ping": true }            → { ok, version }
#     { "open": "C:\...\x.aep" }  → { ok } of { ok:false, error }
#                                   daarna { stage:"focus", ok, title }
#     { "reveal": "C:\...\map" }  → map in de Verkenner, venster naar voren
#                                   → { ok, front } (sinds versie 3)
# ============================================================

$ErrorActionPreference = 'Stop'
$VERSION = 4
$ALLOWED = @('aep','aepx','prproj','psd','psb','ai','indd','idml','blend','c4d','mogrt',
             'xd','sketch','fig','aup3','fla','drp','hip','ma','mb','max')
$FOCUS_MAX_S = 90

$stdin  = [Console]::OpenStandardInput()
$stdout = [Console]::OpenStandardOutput()

function Read-Exact([int]$n) {
  $buf = New-Object byte[] $n
  $got = 0
  while ($got -lt $n) {
    $r = $stdin.Read($buf, $got, $n - $got)
    if ($r -le 0) { return $null }
    $got += $r
  }
  return ,$buf
}

function Send($obj) {
  $bytes = [Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Compress))
  $stdout.Write([BitConverter]::GetBytes([int]$bytes.Length), 0, 4)
  $stdout.Write($bytes, 0, $bytes.Length)
  $stdout.Flush()
}

# ── Venster naar voren ───────────────────────────────────────────────────
# Windows laat een achtergrondproces niet zomaar een ander venster naar
# voren halen. Twee bekende omwegen: een Alt-toets simuleren, en anders
# even meeliften op de invoer van het voorgrondvenster (AttachThreadInput).
function Initialize-Win32 {
  Add-Type -Namespace GF -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
[DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
[DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
[DllImport("shlwapi.dll", CharSet = CharSet.Unicode)]
public static extern int AssocQueryString(int flags, int str, string assoc, string extra, System.Text.StringBuilder outStr, ref uint outLen);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
'@
}

function Get-AppExe([string]$ext) {
  $sb = New-Object Text.StringBuilder 1024
  [uint32]$len = 1024
  # ASSOCSTR_EXECUTABLE, werkwoord "open" (zonder werkwoord: geen koppeling, gemeten)
  $hr = [GF.Win]::AssocQueryString(0, 2, ".$ext", 'open', $sb, [ref]$len)
  if ($hr -ne 0) { return $null }
  return $sb.ToString()
}

# Eerst de Alt-toets (Windows staat dan toe dat wij het voorgrondvenster
# kiezen): meteen terug. Het meeliften op de invoer van de browser
# (AttachThreadInput) blokkeerde ± 2 s (gemeten 2026-10-15): enkel nog als
# dat niet lukte. (SwitchToThisWindow, wat alt-tab doet, werkt niet vanuit
# een achtergrondproces: gemeten.)
function Set-Front([IntPtr]$h) {
  if ([GF.Win]::IsIconic($h)) { [GF.Win]::ShowWindow($h, 9) | Out-Null }   # SW_RESTORE
  [GF.Win]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)            # Alt neer
  [GF.Win]::SetForegroundWindow($h) | Out-Null
  [GF.Win]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)            # Alt los
  for ($i = 0; $i -lt 5; $i++) {
    if ([GF.Win]::GetForegroundWindow() -eq $h) { return $true }
    Start-Sleep -Milliseconds 40
  }
  $fg = [GF.Win]::GetForegroundWindow()
  $me = [GF.Win]::GetCurrentThreadId()
  $other = [GF.Win]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
  $attached = $false
  if ($other -and $other -ne $me) { $attached = [GF.Win]::AttachThreadInput($me, $other, $true) }
  [GF.Win]::BringWindowToTop($h) | Out-Null
  [GF.Win]::SetForegroundWindow($h) | Out-Null
  if ($attached) { [GF.Win]::AttachThreadInput($me, $other, $false) | Out-Null }
  if ([GF.Win]::GetForegroundWindow() -ne $h) {
    [GF.Win]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)          # Alt neer
    [GF.Win]::SetForegroundWindow($h) | Out-Null
    [GF.Win]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)          # Alt los
  }
  return ([GF.Win]::GetForegroundWindow() -eq $h)
}

function Wait-AndFocus([string]$full) {
  Initialize-Win32
  $ext  = [IO.Path]::GetExtension($full).TrimStart('.').ToLower()
  $base = [IO.Path]::GetFileNameWithoutExtension($full)
  $exe  = Get-AppExe $ext
  if (-not $exe) { return @{ stage = 'focus'; ok = $false; error = "geen programma gekoppeld aan .$ext" } }
  $procName = [IO.Path]::GetFileNameWithoutExtension($exe)

  $last = [IntPtr]::Zero
  $focused = $false
  $title = ''
  $deadline = (Get-Date).AddSeconds($FOCUS_MAX_S)
  while ((Get-Date) -lt $deadline) {
    $wins = @(Get-Process -Name $procName -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero })
    $match = $wins | Where-Object { $_.MainWindowTitle -like "*$base*" } | Select-Object -First 1
    $pick = if ($match) { $match } else { $wins | Select-Object -First 1 }
    if ($pick -and $pick.MainWindowHandle -ne $last) {
      $last = $pick.MainWindowHandle
      $focused = Set-Front $last
      $title = $pick.MainWindowTitle
    }
    if ($match) { break }
    Start-Sleep -Milliseconds 400
  }
  return @{ stage = 'focus'; ok = $focused; title = $title; app = $procName }
}

# ── Map tonen in de Verkenner ────────────────────────────────────────────
# Vensters (en tabbladen) van de Verkenner die deze map tonen: hun HWND.
function Get-FolderWindows([string]$dir) {
  $found = @()
  foreach ($w in (New-Object -ComObject Shell.Application).Windows()) {
    try {
      $p = [string]$w.Document.Folder.Self.Path
      if ($p -and $p.TrimEnd('\') -ieq $dir) { $found += [int64]$w.HWND }
    } catch { }
  }
  return ,$found
}

# Vensters van de Verkenner (klasse CabinetWClass) met hun titel: HWND → titel.
# Snel (enkel user32); de titel is de naam van de map in het actieve tabblad.
function Get-CabinetTitles {
  $map = @{}
  $h = [IntPtr]::Zero
  while ($true) {
    # [NullString]::Value: een gewone $null wordt "" (= enkel vensters zonder titel)
    $h = [GF.Win]::FindWindowEx([IntPtr]::Zero, $h, 'CabinetWClass', [NullString]::Value)
    if ($h -eq [IntPtr]::Zero) { break }
    $sb = New-Object Text.StringBuilder 520
    [void][GF.Win]::GetWindowText($h, $sb, 520)
    $map[[int64]$h] = $sb.ToString()
  }
  return $map
}

# Een nieuw venster (of tabblad) op de map openen en naar voren halen (zoals
# alt-tab). Nieuw, ook als de map al open staat: een bestaand tabblad
# achteraan zou bij het naar voren halen niet in beeld komen.
# Herkennen (gemeten 2026-10-15): een nieuw Verkenner-venster bestaat na
# ± 1 s, de titel "<pad> - File Explorer" volgt na ± 2 s; pas dan is het
# klaar om naar voren te halen. Of een bestaand venster krijgt onze map als
# titel (nieuw tabblad). Shell.Application ziet het nieuwe venster pas na
# ± 3,5 s: enkel nog als vangnet.
function Show-Folder([string]$dir) {
  Initialize-Win32
  $leaf = Split-Path -Leaf $dir
  $titles = Get-CabinetTitles
  Start-Process -FilePath "$env:WINDIR\explorer.exe" -ArgumentList ('"' + $dir + '"')
  $h = 0
  $deadline = (Get-Date).AddSeconds(10)
  # Titel = "map" of "map - Verkenner" (Windows 11, taal van Windows), of
  # het volledige pad (instelling "volledig pad in de titelbalk")
  $isOurs = { param($t) foreach ($x in @($leaf, $dir)) { if ($t -ieq $x -or $t.StartsWith($x + ' - ', [StringComparison]::OrdinalIgnoreCase)) { return $true } }; return $false }
  $cand = 0
  $candAt = $null
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Milliseconds 80
    $now = Get-CabinetTitles
    # Bestaand venster waarvan de titel net onze map werd: nieuw tabblad.
    # Nieuw venster: kandidaat (± 1 s, titel nog "File Explorer").
    if (-not $cand) {
      foreach ($k in $now.Keys) {
        if (-not $titles.ContainsKey($k)) { $cand = $k; $candAt = Get-Date; break }
        if ($titles[$k] -ne $now[$k] -and (& $isOurs $now[$k])) { $h = $k; break }
      }
    }
    if ($h) { break }
    # Het nieuwe venster pas naar voren als het klaar is (titel = onze map,
    # ± 1 s later): in opbouw blokkeerde Set-Front 5,6 s (gemeten 2026-10-15)
    if ($cand -and $now.ContainsKey($cand) -and ((& $isOurs $now[$cand]) -or ((Get-Date) - $candAt).TotalSeconds -gt 4)) { $h = $cand; break }
  }
  if (-not $h -and $cand) { $h = $cand }
  # Vangnet (traag): een venster dat de map toont, via Shell.Application
  if (-not $h) { $now = Get-FolderWindows $dir; if ($now.Count) { $h = $now[$now.Count - 1] } }
  if (-not $h) { return @{ ok = $false; error = 'geen venster van de Verkenner gevonden' } }
  $front = Set-Front ([IntPtr]$h)
  if (-not $front) { Start-Sleep -Milliseconds 300; $front = Set-Front ([IntPtr]$h) }
  return @{ ok = $true; front = $front }
}

try {
  $head = Read-Exact 4
  if ($null -eq $head) { exit 0 }
  $len = [BitConverter]::ToInt32($head, 0)
  if ($len -le 0 -or $len -gt 65536) { Send @{ ok = $false; error = 'ongeldig bericht' }; exit 0 }
  $msg = [Text.Encoding]::UTF8.GetString((Read-Exact $len)) | ConvertFrom-Json

  if ($msg.ping) { Send @{ ok = $true; version = $VERSION }; exit 0 }

  # De echte Downloads-map (kan verplaatst zijn naar een andere schijf)
  $downloads = (New-Object -ComObject Shell.Application).Namespace('shell:Downloads').Self.Path
  $root = [IO.Path]::GetFullPath((Join-Path $downloads 'Digitap+ cache')).TrimEnd('\') + '\'

  # Map tonen (klik op een ZIP in de beoordeelpagina): enkel mappen in de cache
  if ($msg.reveal) {
    $dir = [IO.Path]::GetFullPath([string]$msg.reveal).TrimEnd('\')
    if (-not ($dir + '\').StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
      Send @{ ok = $false; error = 'enkel mappen uit Downloads\Digitap+ cache' }; exit 0
    }
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { Send @{ ok = $false; error = 'map niet gevonden' }; exit 0 }
    Send (Show-Folder $dir)
    exit 0
  }

  $path = [string]$msg.open
  if (-not $path) { Send @{ ok = $false; error = 'geen bestand' }; exit 0 }
  $full = [IO.Path]::GetFullPath($path)

  if (-not $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
    Send @{ ok = $false; error = 'enkel bestanden uit Downloads\Digitap+ cache' }; exit 0
  }
  $ext = [IO.Path]::GetExtension($full).TrimStart('.').ToLower()
  if ($ALLOWED -notcontains $ext) { Send @{ ok = $false; error = "type .$ext wordt niet geopend" }; exit 0 }
  if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { Send @{ ok = $false; error = 'bestand niet gevonden' }; exit 0 }

  # Openen met het standaardprogramma van dat type (bv. After Effects). Via
  # explorer.exe: dan start de al draaiende Verkenner het programma, los van
  # dit hulpprogramma.
  Start-Process -FilePath "$env:WINDIR\explorer.exe" -ArgumentList ('"' + $full + '"')
  Send @{ ok = $true }

  if ($msg.focus) {
    try { Send (Wait-AndFocus $full) }
    catch { Send @{ stage = 'focus'; ok = $false; error = $_.Exception.Message } }
  }
} catch {
  try { Send @{ ok = $false; error = $_.Exception.Message } } catch { }
}
