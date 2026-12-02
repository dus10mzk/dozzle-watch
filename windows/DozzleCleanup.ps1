<#
  2MRW Dozzle Watch - Cleanup (prototype v0.4)
  Measures junk files first, shows you everything, and deletes ONLY the
  categories you pick. Personal folders (Documents, Downloads, Desktop,
  Pictures, Videos) are never touched.
#>

$ErrorActionPreference = 'SilentlyContinue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'DozzleJunk.ps1')

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host ""
Write-Host "  2MRW Dozzle Watch - Cleanup" -ForegroundColor Magenta
Write-Host "  Dozzle is sniffing for junk... nothing gets deleted until you say so." -ForegroundColor Cyan
Write-Host ""

$cats = @(Get-DozzleJunkCategories)
$n = 0
foreach ($c in $cats) {
    $n++
    $c | Add-Member -NotePropertyName Num -NotePropertyValue $n -Force
    $c | Add-Member -NotePropertyName Bytes -NotePropertyValue (Measure-DozzleJunk $c) -Force
}
$total = ($cats | Measure-Object Bytes -Sum).Sum

foreach ($c in $cats) {
    Write-Host ("  [{0}] {1,-30} {2,10}" -f $c.Num, $c.Name, (Format-Size $c.Bytes)) -ForegroundColor White
    Write-Host ("       {0}" -f $c.Note) -ForegroundColor DarkGray
}
Write-Host ""
Write-Host ("  Total: about {0}" -f (Format-Size $total)) -ForegroundColor Green
if (-not $isAdmin) {
    Write-Host "  Tip: right-click 'Run Dozzle Cleanup.bat' > Run as administrator to clean Windows temp files fully." -ForegroundColor Yellow
}
Write-Host ""

$ans = Read-Host "  Type the numbers to clean (example: 1,3,4), A for everything except the Recycle Bin, or Q to quit"
if ($ans -match '^\s*[qQ]') { Write-Host "  No changes made. See you next time!"; exit }
if ($ans -match '^\s*[aA]\s*$') {
    $pick = @($cats | Where-Object { $_.Key -ne 'recycle' })
} else {
    $nums = @($ans -split '[,\s]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ })
    $pick = @($cats | Where-Object { $nums -contains $_.Num })
}
if ($pick.Count -eq 0) { Write-Host "  Nothing picked. No changes made."; exit }

Write-Host ""
$freed = 0
foreach ($c in $pick) {
    if ($c.Key -eq 'recycle') {
        $confirm = Read-Host "  Emptying the Recycle Bin can't be undone. Type YES to empty it"
        if ($confirm -ceq 'YES') {
            Clear-RecycleBin -Force
            $freed += $c.Bytes
            Write-Host "  Recycle Bin emptied." -ForegroundColor Green
        } else {
            Write-Host "  Skipped the Recycle Bin."
        }
        continue
    }
    if ($c.Process.Count -gt 0 -and (Get-Process -Name $c.Process -ErrorAction SilentlyContinue)) {
        Write-Host "  Skipped $($c.Name): that app is still open. Close it, then run cleanup again." -ForegroundColor Yellow
        continue
    }
    $got = 0; $inUse = 0
    foreach ($f in @(Get-DozzleJunkFiles $c)) {
        $len = $f.Length
        Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $f.FullName) { $inUse++ } else { $got += $len }
    }
    $freed += $got
    Write-Host ("  {0}: freed {1}" -f $c.Name, (Format-Size $got)) -ForegroundColor Green
    if ($inUse -gt 0) { Write-Host "    ($inUse file(s) were in use and left alone - that's normal)" -ForegroundColor DarkGray }
}

Write-Host ""
Write-Host ("  Dozzle cleared about {0}! *happy tail wag*" -f (Format-Size $freed)) -ForegroundColor Magenta
Write-Host ""
$deep = Read-Host "  Open Windows' own Storage settings for a deeper clean (old Windows update files, etc.)? (Y/N)"
if ($deep -match '^\s*[yY]') { Start-Process 'ms-settings:storagesense' }
