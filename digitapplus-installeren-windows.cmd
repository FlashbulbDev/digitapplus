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
  Write-Host 'Digitap+ hulpprogramma is geinstalleerd (versie 2).' -ForegroundColor Green
  Write-Host "Map: $dest"
  Write-Host 'Terug naar Digitap: projectbestanden openen voortaan vanzelf.'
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
# ============================================================

$ErrorActionPreference = 'Stop'
$VERSION = 2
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
# voren halen. Twee bekende omwegen: even meeliften op de invoer van het
# voorgrondvenster (AttachThreadInput), en anders een Alt-toets simuleren.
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

function Set-Front([IntPtr]$h) {
  if ([GF.Win]::IsIconic($h)) { [GF.Win]::ShowWindow($h, 9) | Out-Null }   # SW_RESTORE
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

try {
  $head = Read-Exact 4
  if ($null -eq $head) { exit 0 }
  $len = [BitConverter]::ToInt32($head, 0)
  if ($len -le 0 -or $len -gt 65536) { Send @{ ok = $false; error = 'ongeldig bericht' }; exit 0 }
  $msg = [Text.Encoding]::UTF8.GetString((Read-Exact $len)) | ConvertFrom-Json

  if ($msg.ping) { Send @{ ok = $true; version = $VERSION }; exit 0 }

  $path = [string]$msg.open
  if (-not $path) { Send @{ ok = $false; error = 'geen bestand' }; exit 0 }

  # De echte Downloads-map (kan verplaatst zijn naar een andere schijf)
  $downloads = (New-Object -ComObject Shell.Application).Namespace('shell:Downloads').Self.Path
  $root = [IO.Path]::GetFullPath((Join-Path $downloads 'Digitap+ cache')).TrimEnd('\') + '\'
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
