# Shared helpers for Dozzle Watch: the list of safe-to-clean junk locations.
# Used by DozzleWatch.ps1 (to measure) and DozzleCleanup.ps1 (to clean).
# Never touches Documents, Downloads, Desktop, Pictures or any personal files.

function Get-DozzleJunkCategories {
    $la = $env:LOCALAPPDATA
    $ra = $env:APPDATA
    @(
        [pscustomobject]@{ Key = 'usertemp'; Name = 'Your temporary files'; Paths = @($env:TEMP); MinAgeHours = 24; Process = @()
            Note = 'Leftovers from installers and apps. Anything from the last 24 hours is kept.' }
        [pscustomobject]@{ Key = 'wintemp'; Name = 'Windows temporary files'; Paths = @("$env:windir\Temp"); MinAgeHours = 24; Process = @()
            Note = 'Cleans fully only with "Run as administrator".' }
        [pscustomobject]@{ Key = 'crash'; Name = 'Crash dumps and error reports'; Paths = @("$la\CrashDumps", "$la\Microsoft\Windows\WER"); MinAgeHours = 0; Process = @()
            Note = 'Saved after apps crash. Safe to remove.' }
        [pscustomobject]@{ Key = 'chrome'; Name = 'Chrome cache'; Paths = @("$la\Google\Chrome\User Data\*\Cache\Cache_Data", "$la\Google\Chrome\User Data\*\Code Cache"); MinAgeHours = 0; Process = @('chrome')
            Note = 'Logins, passwords and history are kept. Close Chrome first.' }
        [pscustomobject]@{ Key = 'edge'; Name = 'Edge cache'; Paths = @("$la\Microsoft\Edge\User Data\*\Cache\Cache_Data", "$la\Microsoft\Edge\User Data\*\Code Cache"); MinAgeHours = 0; Process = @('msedge')
            Note = 'Logins, passwords and history are kept. Close Edge first.' }
        [pscustomobject]@{ Key = 'adobe'; Name = 'Adobe media cache'; Paths = @("$ra\Adobe\Common\Media Cache Files", "$ra\Adobe\Common\Media Cache"); MinAgeHours = 0; Process = @('Adobe Premiere Pro', 'AfterFX', 'Adobe Media Encoder', 'Audition')
            Note = 'Premiere/After Effects rebuild it when needed. Close Adobe apps first. (Default location only.)' }
        [pscustomobject]@{ Key = 'recycle'; Name = 'Recycle Bin'; Paths = @(); MinAgeHours = 0; Process = @()
            Note = 'Emptying it is permanent - take a look inside first.' }
    )
}

function Get-DozzleJunkFiles($cat) {
    if ($cat.Key -eq 'recycle') { return @() }
    $cut = (Get-Date).AddHours(-$cat.MinAgeHours)
    foreach ($pattern in $cat.Paths) {
        foreach ($p in @(Resolve-Path -Path $pattern -ErrorAction SilentlyContinue)) {
            Get-ChildItem -LiteralPath $p.Path -Recurse -Force -File -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt $cut }
        }
    }
}

function Get-DozzleRecycleBytes {
    $sum = 0
    $ns = (New-Object -ComObject Shell.Application).NameSpace(10)
    if ($ns) { foreach ($i in $ns.Items()) { $sum += [double]$i.ExtendedProperty('Size') } }
    $sum
}

function Measure-DozzleJunk($cat) {
    if ($cat.Key -eq 'recycle') { return [double](Get-DozzleRecycleBytes) }
    $s = (Get-DozzleJunkFiles $cat | Measure-Object Length -Sum).Sum
    if ($s) { [double]$s } else { [double]0 }
}

function Format-Size($b) {
    if ($b -ge 1GB) { '{0:N1} GB' -f ($b / 1GB) }
    elseif ($b -ge 1MB) { '{0:N0} MB' -f ($b / 1MB) }
    else { '{0:N0} KB' -f ($b / 1KB) }
}
