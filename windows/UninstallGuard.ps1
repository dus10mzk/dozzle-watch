<#
  Turns off Dozzle Guard and removes it from Windows startup.
  Your settings in %APPDATA%\DozzleWatch are kept unless you choose to delete them.
#>
$ErrorActionPreference = 'SilentlyContinue'
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'Dozzle Guard.lnk'
Remove-Item -LiteralPath $lnk -Force
Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
    Where-Object { $_.CommandLine -match 'DozzleGuard\.ps1' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Write-Host ""
Write-Host "  Dozzle Guard is off and will not start with Windows." -ForegroundColor Green
$ans = Read-Host "  Also delete your Dozzle settings (My Person, counts, your Dozzle log)? Type YES to delete"
if ($ans -ceq 'YES') {
    Remove-Item -LiteralPath (Join-Path $env:APPDATA 'DozzleWatch') -Recurse -Force
    Write-Host "  Settings deleted."
} else {
    Write-Host "  Settings kept."
}
