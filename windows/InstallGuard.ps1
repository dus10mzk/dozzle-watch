<#
  Turns on Dozzle Guard: asks for My Person (optional), adds Dozzle Guard to
  Windows startup for this user only (no admin needed), and starts it now.
#>
$ErrorActionPreference = 'SilentlyContinue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$dataDir = Join-Path $env:APPDATA 'DozzleWatch'
if (-not (Test-Path $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
$settingsPath = Join-Path $dataDir 'settings.json'

Write-Host ""
Write-Host "  2MRW Dozzle Guard setup" -ForegroundColor Magenta
Write-Host "  Dozzle Guard sits by your clock and warns you if a remote-control app starts." -ForegroundColor Cyan
Write-Host ""
Write-Host "  My Person is someone you trust to call when something feels wrong."
Write-Host "  (Press Enter to skip any question.)"
$name = Read-Host "  Their name"
$phone = Read-Host "  Their phone number"
$email = Read-Host "  Their email (for the monthly note - optional)"

$settings = [pscustomobject]@{
    personName = $name.Trim(); personPhone = $phone.Trim(); personEmail = $email.Trim()
    voice = $true; trusted = @()
}
if (Test-Path $settingsPath) {
    try {
        $old = Get-Content -Raw $settingsPath | ConvertFrom-Json
        if (-not $settings.personName) { $settings.personName = $old.personName }
        if (-not $settings.personPhone) { $settings.personPhone = $old.personPhone }
        if (-not $settings.personEmail) { $settings.personEmail = $old.personEmail }
        if ($old.trusted) { $settings.trusted = $old.trusted }
    } catch { }
}
$settings | ConvertTo-Json -Depth 5 | Set-Content -Path $settingsPath -Encoding UTF8

# Startup shortcut for this user
$startup = [Environment]::GetFolderPath('Startup')
$lnk = Join-Path $startup 'Dozzle Guard.lnk'
$guard = Join-Path $here 'DozzleGuard.ps1'
$shell = New-Object -ComObject WScript.Shell
$s = $shell.CreateShortcut($lnk)
$s.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$s.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$guard`""
$s.WorkingDirectory = $here
$icon = Join-Path $here 'dozzle.ico'
if (Test-Path $icon) { $s.IconLocation = $icon }
$s.Description = 'Dozzle Guard - 2MRW VRSE'
$s.Save()

Start-Process -FilePath $s.TargetPath -ArgumentList $s.Arguments -WindowStyle Hidden
Write-Host ""
Write-Host "  Dozzle Guard is on, and will start by itself when you sign in." -ForegroundColor Green
Write-Host "  Look for the Dozzle icon by your clock (you may need to click the ^ arrow)."
Write-Host "  Stuck on a scary page? Press Ctrl + Alt + D."
