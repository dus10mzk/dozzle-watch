<#
  2MRW Dozzle Guard - prototype v0.6
  Sits in the system tray (bottom-right, by the clock) and watches for the
  moment scammers need: a remote-control app starting on this PC.

  - Alarm when AnyDesk, TeamViewer, UltraViewer, Quick Assist and similar apps start
  - "Get me out" key (Ctrl + Alt + D) closes every web browser when a fake
    warning page takes over the screen
  - Monthly checkup reminder, and an optional monthly note for My Person
  - "My Dozzle log": a private list of every alarm, where you mark each one
    "Real scam" or "False alarm" so Dozzle learns what is normal on this PC
  Nothing is sent anywhere. Settings live in %APPDATA%\DozzleWatch.
  Start it with "Install Dozzle Guard.bat". Remove it with "Uninstall Dozzle Guard.bat".
#>

$ErrorActionPreference = 'SilentlyContinue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Speech
[System.Windows.Forms.Application]::EnableVisualStyles()

# ---------- one copy only ----------
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\DozzleGuard2MRW', [ref]$created)
if (-not $created) { exit }

# ---------- settings and state ----------
$dataDir = Join-Path $env:APPDATA 'DozzleWatch'
if (-not (Test-Path $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
$settingsPath = Join-Path $dataDir 'settings.json'
$statePath = Join-Path $dataDir 'state.json'

function Read-Json($path, $default) {
    if (Test-Path $path) {
        try { return (Get-Content -Raw -Path $path | ConvertFrom-Json) } catch { }
    }
    return $default
}
function Save-Json($obj, $path) { $obj | ConvertTo-Json -Depth 5 | Set-Content -Path $path -Encoding UTF8 }

$settings = Read-Json $settingsPath ([pscustomobject]@{ personName = ''; personPhone = ''; personEmail = ''; voice = $true; trusted = @() })
$state = Read-Json $statePath ([pscustomobject]@{ alerts = 0; closed = 0; browserRescues = 0; monthStart = (Get-Date).ToString('yyyy-MM-dd'); lastReminder = '' })
foreach ($p in 'alerts', 'closed', 'browserRescues') { if ($null -eq $state.$p) { $state | Add-Member -NotePropertyName $p -NotePropertyValue 0 -Force } }
if (-not $settings.trusted) { $settings | Add-Member -NotePropertyName trusted -NotePropertyValue @() -Force }

# ---------- English or Spanish (new screens follow the Windows language) ----------
$isEs = ([System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'es')
function L($en, $es) { if ($script:isEs) { return $es } else { return $en } }

# ---------- private log: every alarm, kept only on this PC ----------
$logPath = Join-Path $dataDir 'log.json'
function Read-Log {
    if (Test-Path $logPath) {
        try { $list = Get-Content -Raw -Path $logPath -Encoding UTF8 | ConvertFrom-Json; return @($list) } catch { }
    }
    return @()
}
function Save-Log($entries) {
    $entries = @($entries | Where-Object { $_ })
    if ($entries.Count -gt 200) { $entries = $entries[0..199] }
    ConvertTo-Json -InputObject $entries -Depth 4 | Set-Content -Path $logPath -Encoding UTF8
}
function Add-Log($kind, $what, $proc) {
    $entry = [pscustomobject]@{
        id = [guid]::NewGuid().ToString('N').Substring(0, 10)
        time = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        kind = $kind; what = $what; proc = $proc; action = ''; verdict = ''
    }
    Save-Log (@($entry) + @(Read-Log))
    return $entry.id
}
function Set-LogField($id, $field, $value) {
    $entries = @(Read-Log)
    foreach ($e in $entries) { if ($e.id -eq $id) { $e | Add-Member -NotePropertyName $field -NotePropertyValue $value -Force } }
    Save-Log $entries
}

function Person-Label {
    $n = $settings.personName
    if (-not $n) { $n = 'My Person' }
    if ($settings.personPhone) { return "$n  $($settings.personPhone)" }
    return $n
}

# ---------- voice ----------
$speech = New-Object System.Speech.Synthesis.SpeechSynthesizer
$speech.Rate = -1
function Say($text) { if ($settings.voice) { try { $speech.SpeakAsyncCancelAll(); $speech.SpeakAsync($text) | Out-Null } catch { } } }

# ---------- tray icon ----------
$tray = New-Object System.Windows.Forms.NotifyIcon
$icoPath = Join-Path $here 'dozzle.ico'
if (Test-Path $icoPath) { $tray.Icon = New-Object System.Drawing.Icon($icoPath) } else { $tray.Icon = [System.Drawing.SystemIcons]::Shield }
$tray.Text = 'Dozzle Guard is watching out for you'
$tray.Visible = $true

# ---------- the remote-control apps scammers use ----------
$remotePattern = 'anydesk|teamviewer|ultraviewer|rustdesk|screenconnect|connectwisecontrol|quickassist|supremo|awesun|aweray|splashtop|srserver|logmein|lmiguardian|isllight|remotepc|za_connect|zohoassist|zohomeeting|aeroadmin|ammyy|litemanager|getscreen|hoptodesk|dwagnt|dwagent|remoteutilities|rutserv|rfusclient'
$seen = @{}
$snoozeUntil = Get-Date '2000-01-01'
foreach ($p in Get-Process) { $seen[$p.Id] = $true }   # apps already open when Guard starts are noted, not alarmed

function Friendly-Name($procName) {
    $n = $procName.ToLower()
    if ($n -match 'anydesk') { return 'AnyDesk' }
    if ($n -match 'teamviewer') { return 'TeamViewer' }
    if ($n -match 'ultraviewer') { return 'UltraViewer' }
    if ($n -match 'quickassist') { return 'Quick Assist' }
    if ($n -match 'screenconnect|connectwise') { return 'ScreenConnect' }
    if ($n -match 'rustdesk') { return 'RustDesk' }
    if ($n -match 'zoho|za_connect') { return 'Zoho Assist' }
    if ($n -match 'splashtop|srserver') { return 'Splashtop' }
    if ($n -match 'logmein|lmi') { return 'LogMeIn' }
    return $procName
}

# ---------- big friendly alarm window ----------
function New-BigForm($title, $color) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $title
    $f.TopMost = $true
    $f.StartPosition = 'CenterScreen'
    $f.FormBorderStyle = 'FixedDialog'
    $f.MaximizeBox = $false; $f.MinimizeBox = $false
    $f.ClientSize = New-Object System.Drawing.Size(640, 460)
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 13)
    if (Test-Path $icoPath) { $f.Icon = New-Object System.Drawing.Icon($icoPath) }
    $bar = New-Object System.Windows.Forms.Panel
    $bar.Dock = 'Top'; $bar.Height = 110; $bar.BackColor = $color
    $f.Controls.Add($bar)
    $pic = New-Object System.Windows.Forms.PictureBox
    $png = Join-Path $here 'dozzle.png'
    if (Test-Path $png) { $pic.Image = [System.Drawing.Image]::FromFile($png) }
    elseif (Test-Path $icoPath) { $pic.Image = (New-Object System.Drawing.Icon($icoPath, 96, 96)).ToBitmap() }
    $pic.SizeMode = 'Zoom'; $pic.Location = New-Object System.Drawing.Point(16, 8); $pic.Size = New-Object System.Drawing.Size(96, 96)
    $bar.Controls.Add($pic)
    $h = New-Object System.Windows.Forms.Label
    $h.Text = $title; $h.ForeColor = [System.Drawing.Color]::White
    $h.Font = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Bold)
    $h.Location = New-Object System.Drawing.Point(124, 14); $h.Size = New-Object System.Drawing.Size(500, 86)
    $bar.Controls.Add($h)
    return $f
}
function Add-Text($form, $text, $y, $height) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point(24, $y); $l.Size = New-Object System.Drawing.Size(592, $height)
    $form.Controls.Add($l)
}
function Add-Button($form, $text, $x, $y, $w, $color, $result) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, $y); $b.Size = New-Object System.Drawing.Size($w, 64)
    $b.BackColor = $color; $b.ForeColor = [System.Drawing.Color]::White; $b.FlatStyle = 'Flat'
    $b.Font = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
    $b.DialogResult = $result
    $form.Controls.Add($b)
    return $b
}
$red = [System.Drawing.Color]::FromArgb(229, 57, 79)
$green = [System.Drawing.Color]::FromArgb(31, 157, 90)
$purple = [System.Drawing.Color]::FromArgb(123, 79, 208)
$gray = [System.Drawing.Color]::FromArgb(91, 100, 114)

function Show-RemoteAlarm($proc) {
    $name = Friendly-Name $proc.ProcessName
    $state.alerts = [int]$state.alerts + 1; Save-Json $state $statePath
    $logId = Add-Log 'remote-app' $name $proc.ProcessName
    $f = New-BigForm 'Wait! Is someone on the phone with you?' $red
    Add-Text $f "$name just started. It lets another person see and control this computer." 124 56
    Add-Text $f "If a caller told you to open it - about a virus, a refund, your bank or your account - it's a scam. Hang up. Real companies don't call you to do this." 182 84
    Add-Text $f ("If you're unsure, call " + (Person-Label) + ".") 270 40
    $close = Add-Button $f 'Close it now' 24 330 290 $red ([System.Windows.Forms.DialogResult]::Yes)
    $ok = Add-Button $f 'I know this person' 326 330 290 $gray ([System.Windows.Forms.DialogResult]::No)
    $f.AcceptButton = $close
    Say "Wait. Is someone on the phone with you? $name just started. If a caller told you to open it, it's a scam. Hang up."
    $answer = $f.ShowDialog()
    if ($answer -eq [System.Windows.Forms.DialogResult]::Yes) {
        Get-Process | Where-Object { $_.ProcessName -eq $proc.ProcessName } | Stop-Process -Force
        $state.closed = [int]$state.closed + 1; Save-Json $state $statePath
        Set-LogField $logId 'action' 'closed'
        $tray.ShowBalloonTip(8000, 'Closed', "$name is closed. Turn off Wi-Fi if they were already on your screen, then call your bank if you shared bank details.", 'Info')
        Say "Closed. If they already saw your screen, turn off the Wi-Fi and call someone you trust."
    } else {
        Set-LogField $logId 'action' 'known'
        $script:snoozeUntil = (Get-Date).AddMinutes(30)
    }
}

function Get-MeOut {
    $f = New-BigForm 'Get me out' $purple
    Add-Text $f 'Is a scary page stuck on your screen, saying your computer is infected and to call a number?' 124 60
    Add-Text $f "It's fake. Dozzle can close all your web browsers right now. Don't call the number. When you open your browser again, if it asks to restore pages, choose No." 190 84
    $yes = Add-Button $f 'Close my browsers' 24 330 290 $purple ([System.Windows.Forms.DialogResult]::Yes)
    $no = Add-Button $f 'Never mind' 326 330 290 $gray ([System.Windows.Forms.DialogResult]::No)
    Say "That scary page is fake. Do not call the number. I can close your web browsers now."
    if ($f.ShowDialog() -eq [System.Windows.Forms.DialogResult]::Yes) {
        Get-Process -Name chrome, msedge, firefox, brave, opera, opera_gx, vivaldi, iexplore | Stop-Process -Force
        $state.browserRescues = [int]$state.browserRescues + 1; Save-Json $state $statePath
        Add-Log 'rescue' (L 'Fake page closed' 'Página falsa cerrada') '' | Out-Null
        $tray.ShowBalloonTip(8000, 'You are safe', 'The fake page is closed. Run a quick virus scan in Windows Security to be sure.', 'Info')
        Say "The fake page is closed. You are safe."
    }
}

# ---------- monthly report for My Person (nothing is sent automatically) ----------
function Build-Report {
    $last = Read-Json (Join-Path $dataDir 'last-checkup.json') $null
    $pc = $env:COMPUTERNAME
    if ($last) {
        if ([int]$last.bad -gt 0) { $status = "NEEDS A LOOK ($($last.bad) to fix, $($last.warn) heads-up)" }
        elseif ([int]$last.warn -gt 0) { $status = "MOSTLY GOOD ($($last.warn) heads-up)" }
        else { $status = 'ALL GREEN' }
        $when = $last.date
    } else { $status = 'no checkup yet'; $when = 'never' }
    $entries = @(Read-Log)
    $scams = @($entries | Where-Object { $_.verdict -eq 'scam' }).Count
    $falseAlarms = @($entries | Where-Object { $_.verdict -eq 'ok' }).Count
    return "Dozzle Watch monthly check for $pc`r`nSafety checkup: $status (last run: $when)`r`nRemote-control alarms: $($state.alerts), closed: $($state.closed)`r`nFake-page rescues: $($state.browserRescues)`r`nMarked as real scams: $scams, false alarms: $falseAlarms`r`n(Only these numbers are shared. No messages, files or browsing.)"
}
function Send-Report {
    $report = Build-Report
    [System.Windows.Forms.Clipboard]::SetText($report)
    if ($settings.personEmail) {
        $subject = [uri]::EscapeDataString('Dozzle Watch monthly check')
        $body = [uri]::EscapeDataString($report)
        Start-Process ("mailto:" + $settings.personEmail + "?subject=$subject&body=$body")
    }
    [System.Windows.Forms.MessageBox]::Show("Your report is copied. Paste it into a text or email to " + (Person-Label) + ".`r`n`r`n" + $report, 'Dozzle Watch', 'OK', 'Information') | Out-Null
}

function Run-Checkup {
    $script = Join-Path $here 'DozzleWatch.ps1'
    Start-Process powershell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$script`"")
}

# ---------- My Dozzle log window ----------
function Kind-Text($e) {
    if ($e.kind -eq 'remote-app') { return (L "Remote-control app: $($e.what)" "App de control remoto: $($e.what)") }
    if ($e.kind -eq 'rescue') { return (L 'Fake page closed (Get me out)' 'Página falsa cerrada (Sácame de aquí)') }
    return $e.what
}
function Verdict-Text($v) {
    if ($v -eq 'scam') { return (L 'Real scam' 'Estafa de verdad') }
    if ($v -eq 'ok') { return (L 'False alarm' 'Falsa alarma') }
    return (L '(not answered)' '(sin respuesta)')
}
function Show-Log {
    $f = New-BigForm (L 'My Dozzle log' 'Mi registro de Dozzle') $purple
    $f.ClientSize = New-Object System.Drawing.Size(760, 700)
    $intro = New-Object System.Windows.Forms.Label
    $intro.Text = (L 'Every time Dozzle Guard warned you. Pick one, then tell Dozzle if it was a real scam or a false alarm. That is how it learns. This list stays on this computer.' 'Cada vez que Dozzle Guard te avisó. Elige uno y dile a Dozzle si fue una estafa de verdad o una falsa alarma. Así aprende. Esta lista se queda en esta computadora.')
    $intro.Location = New-Object System.Drawing.Point(24, 118); $intro.Size = New-Object System.Drawing.Size(712, 64)
    $f.Controls.Add($intro)

    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false
    $lv.Location = New-Object System.Drawing.Point(24, 186); $lv.Size = New-Object System.Drawing.Size(712, 220)
    $lv.Font = New-Object System.Drawing.Font('Segoe UI', 12)
    [void]$lv.Columns.Add((L 'When' 'Cuándo'), 170)
    [void]$lv.Columns.Add((L 'What happened' 'Qué pasó'), 340)
    [void]$lv.Columns.Add((L 'Your answer' 'Tu respuesta'), 180)
    $f.Controls.Add($lv)

    $trustLabel = New-Object System.Windows.Forms.Label
    $trustLabel.Location = New-Object System.Drawing.Point(24, 492); $trustLabel.Size = New-Object System.Drawing.Size(712, 64)
    $f.Controls.Add($trustLabel)

    $fill = {
        $lv.Items.Clear()
        foreach ($e in @(Read-Log)) {
            $when = $e.time; try { $when = ([datetime]$e.time).ToString('g') } catch { }
            $it = New-Object System.Windows.Forms.ListViewItem($when)
            [void]$it.SubItems.Add((Kind-Text $e)); [void]$it.SubItems.Add((Verdict-Text $e.verdict))
            $it.Tag = $e.id
            [void]$lv.Items.Add($it)
        }
        if ($lv.Items.Count -eq 0) {
            $it = New-Object System.Windows.Forms.ListViewItem((L 'Nothing here yet.' 'Todavía no hay nada.'))
            [void]$lv.Items.Add($it)
        }
        $apps = @($settings.trusted | Where-Object { $_ })
        if ($apps.Count) { $trustLabel.Text = (L "Apps you trust (no alarm): $($apps -join ', ')" "Apps en las que confías (sin alarma): $($apps -join ', ')") }
        else { $trustLabel.Text = (L 'Apps you trust (no alarm): none. Dozzle warns about every remote-control app.' 'Apps en las que confías (sin alarma): ninguna. Dozzle avisa de toda app de control remoto.') }
    }
    $selected = {
        if ($lv.SelectedItems.Count -and $lv.SelectedItems[0].Tag) { return $lv.SelectedItems[0].Tag }
        [System.Windows.Forms.MessageBox]::Show((L 'First click a line in the list.' 'Primero toca una línea de la lista.'), 'Dozzle Watch', 'OK', 'Information') | Out-Null
        return $null
    }

    $bScam = Add-Button $f (L 'Real scam' 'Estafa de verdad') 24 414 228 $red ([System.Windows.Forms.DialogResult]::None)
    $bOk = Add-Button $f (L 'False alarm' 'Falsa alarma') 266 414 228 $gray ([System.Windows.Forms.DialogResult]::None)
    $bRead = Add-Button $f (L 'Read it to me' 'Léemelo') 508 414 228 $purple ([System.Windows.Forms.DialogResult]::None)
    $bUntrust = Add-Button $f (L 'Stop trusting all apps' 'Dejar de confiar en todas') 24 562 350 $gray ([System.Windows.Forms.DialogResult]::None)
    $bClear = Add-Button $f (L 'Clear my log' 'Borrar mi registro') 386 562 350 $red ([System.Windows.Forms.DialogResult]::None)
    $bClose = Add-Button $f (L 'Close' 'Cerrar') 24 630 712 $green ([System.Windows.Forms.DialogResult]::OK)
    $f.CancelButton = $bClose

    $bScam.add_Click({
        $id = & $selected; if (-not $id) { return }
        Set-LogField $id 'verdict' 'scam'
        $e = @(Read-Log) | Where-Object { $_.id -eq $id } | Select-Object -First 1
        if ($e.proc -and ($settings.trusted -contains $e.proc)) {
            $settings.trusted = @($settings.trusted | Where-Object { $_ -ne $e.proc }); Save-Json $settings $settingsPath
        }
        Say (L 'Thank you. Dozzle will keep warning you about this.' 'Gracias. Dozzle te seguirá avisando de esto.')
        & $fill
    })
    $bOk.add_Click({
        $id = & $selected; if (-not $id) { return }
        Set-LogField $id 'verdict' 'ok'
        $e = @(Read-Log) | Where-Object { $_.id -eq $id } | Select-Object -First 1
        if ($e.kind -eq 'remote-app' -and $e.proc -and ($settings.trusted -notcontains $e.proc)) {
            $q = (L "Stop warning when $($e.what) starts on this computer?`r`n`r`nOnly say Yes if YOU use $($e.what) with someone you know, like family.`r`nIf a caller told you to do this, say No. It's a scam." "¿Dejar de avisar cuando $($e.what) se abra en esta computadora?`r`n`r`nSolo di Sí si TÚ usas $($e.what) con alguien que conoces, como tu familia.`r`nSi alguien por teléfono te dijo que lo hicieras, di No. Es una estafa.")
            Say (L 'Only say yes if you use this app with someone you know. If a caller told you to do this, say no.' 'Solo di sí si usas esta app con alguien que conoces. Si alguien por teléfono te dijo que lo hicieras, di no.')
            if ([System.Windows.Forms.MessageBox]::Show($q, 'Dozzle Watch', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning, [System.Windows.Forms.MessageBoxDefaultButton]::Button2) -eq [System.Windows.Forms.DialogResult]::Yes) {
                $settings.trusted = @(@($settings.trusted) + $e.proc | Where-Object { $_ }); Save-Json $settings $settingsPath
            }
        }
        & $fill
    })
    $bRead.add_Click({
        $entries = @(Read-Log)
        $open = @($entries | Where-Object { -not $_.verdict }).Count
        $text = (L "Dozzle Guard warned you $($entries.Count) times. $open still need your answer. " "Dozzle Guard te avisó $($entries.Count) veces. Faltan $open por responder. ")
        foreach ($e in ($entries | Select-Object -First 5)) { $text += (Kind-Text $e) + '. ' + (Verdict-Text $e.verdict) + '. ' }
        Say $text
    })
    $bUntrust.add_Click({
        $settings.trusted = @(); Save-Json $settings $settingsPath
        Say (L 'Done. Dozzle will warn you about every remote-control app again.' 'Listo. Dozzle te avisará otra vez de toda app de control remoto.')
        & $fill
    })
    $bClear.add_Click({
        $q = (L 'Clear your whole Dozzle log? The apps you trust stay as they are.' '¿Borrar todo tu registro de Dozzle? Las apps en las que confías se quedan igual.')
        if ([System.Windows.Forms.MessageBox]::Show($q, 'Dozzle Watch', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question, [System.Windows.Forms.MessageBoxDefaultButton]::Button2) -eq [System.Windows.Forms.DialogResult]::Yes) { Save-Log @(); & $fill }
    })
    & $fill
    Say (L 'This is your Dozzle log. Tell Dozzle if each warning was a real scam or a false alarm.' 'Este es tu registro de Dozzle. Dile a Dozzle si cada aviso fue una estafa de verdad o una falsa alarma.')
    [void]$f.ShowDialog()
}

# ---------- tray menu ----------
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Font = New-Object System.Drawing.Font('Segoe UI', 12)
$miCheck = $menu.Items.Add('Run my safety checkup')
$miOut = $menu.Items.Add('Get me out of a scary page   (Ctrl+Alt+D)')
$miPerson = $menu.Items.Add('Call ' + (Person-Label))
$miLog = $menu.Items.Add((L 'My Dozzle log' 'Mi registro de Dozzle'))
$miReport = $menu.Items.Add('Send my monthly report to My Person')
$miPause = $menu.Items.Add('Pause alarms for 1 hour')
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miQuit = $menu.Items.Add('Turn off Dozzle Guard')
$tray.ContextMenuStrip = $menu
$miCheck.add_Click({ Run-Checkup })
$miOut.add_Click({ Get-MeOut })
$miPerson.add_Click({ [System.Windows.Forms.MessageBox]::Show(('Call ' + (Person-Label) + ' from your phone.'), 'My Person', 'OK', 'Information') | Out-Null })
$miLog.add_Click({ Show-Log })
$miReport.add_Click({ Send-Report })
$miPause.add_Click({ $script:snoozeUntil = (Get-Date).AddHours(1); $tray.ShowBalloonTip(4000, 'Paused', 'Dozzle Guard alarms are paused for 1 hour.', 'Info') })
# Clicking the icon opens the menu. (Double-click used to open "Get me out", which surprised people.)
$showMenu = [System.Windows.Forms.NotifyIcon].GetMethod('ShowContextMenu', [System.Reflection.BindingFlags]'Instance,NonPublic')
$tray.add_MouseUp({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left -and $showMenu) { $showMenu.Invoke($tray, $null) } })

# ---------- Ctrl+Alt+D hotkey ----------
$hotkeySource = @'
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;
public class DozzleHotkey : NativeWindow, IDisposable {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hWnd, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr hWnd, int id);
    public volatile bool Pressed;
    public bool Registered;
    public DozzleHotkey() {
        CreateHandle(new CreateParams());
        Registered = RegisterHotKey(Handle, 1, 0x0001 | 0x0002 | 0x4000, 0x44);
    }
    protected override void WndProc(ref Message m) {
        if (m.Msg == 0x0312) { Pressed = true; }
        base.WndProc(ref m);
    }
    public void Dispose() { UnregisterHotKey(Handle, 1); DestroyHandle(); }
}
'@
$hotkey = $null
try {
    Add-Type -TypeDefinition $hotkeySource -ReferencedAssemblies System.Windows.Forms
    $hotkey = New-Object DozzleHotkey
} catch { }

# ---------- the watch loop ----------
$busy = $false
$meOutQuietUntil = Get-Date '2000-01-01'
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2500
$tick = 0
$timer.add_Tick({
    if ($script:busy) { return }
    $script:busy = $true
    try {
        if ($hotkey -and $hotkey.Pressed) {
            $hotkey.Pressed = $false
            # ignore extra presses for 20 seconds after the window closes, so it never pops up again and again
            if ((Get-Date) -gt $script:meOutQuietUntil) { Get-MeOut; $script:meOutQuietUntil = (Get-Date).AddSeconds(20) }
        }
        $now = Get-Date
        foreach ($p in Get-Process) {
            if ($seen.ContainsKey($p.Id)) { continue }
            $seen[$p.Id] = $true
            if ($p.ProcessName -match $remotePattern -and $now -gt $script:snoozeUntil -and ($settings.trusted -notcontains $p.ProcessName)) {
                Show-RemoteAlarm $p
            }
        }
        $script:tick++
        if ($script:tick % 1440 -eq 1) {   # about once an hour
            $last = Read-Json (Join-Path $dataDir 'last-checkup.json') $null
            $due = $true
            if ($last -and $last.date) { try { $due = ((Get-Date) - [datetime]$last.date).TotalDays -ge 30 } catch { } }
            $today = (Get-Date).ToString('yyyy-MM-dd')
            if ($due -and $state.lastReminder -ne $today) {
                $state.lastReminder = $today; Save-Json $state $statePath
                $tray.ShowBalloonTip(10000, 'Time for your monthly Dozzle checkup', 'Right-click the Dozzle icon by the clock and choose "Run my safety checkup".', 'Info')
            }
        }
    } finally { $script:busy = $false }
})
$timer.Start()

$quitAction = {
    $timer.Stop()
    if ($hotkey) { $hotkey.Dispose() }
    $tray.Visible = $false
    $tray.Dispose()
    [System.Windows.Forms.Application]::Exit()
}
$miQuit.add_Click($quitAction)

if (-not $hotkey -or -not $hotkey.Registered) {
    $tray.ShowBalloonTip(6000, 'Dozzle Guard is on', 'Watching out for you. (The Ctrl+Alt+D key is in use by another app - use the Dozzle icon instead.)', 'Info')
} else {
    $tray.ShowBalloonTip(6000, 'Dozzle Guard is on', 'Watching out for you. Stuck on a scary page? Press Ctrl + Alt + D.', 'Info')
}

$ctx = New-Object System.Windows.Forms.ApplicationContext
[System.Windows.Forms.Application]::Run($ctx)
$mutex.ReleaseMutex()
