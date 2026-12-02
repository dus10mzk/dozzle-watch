<#
  2MRW Dozzle Watch - prototype v0.6
  A free, READ-ONLY safety checkup for Windows 10/11, guided by a Dozzle.
  It changes nothing on the PC. It only looks, then writes a report to the
  Desktop and opens it in your browser.

  Optional: put your own Dozzle art next to this script as "dozzle.png" and
  the report will use it instead of the placeholder drawing.
#>

$ErrorActionPreference = 'SilentlyContinue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$results = New-Object System.Collections.Generic.List[object]

function Add-Result($Area, $Status, $Title, $Detail, $Fix) {
    $results.Add([pscustomobject]@{ Area = $Area; Status = $Status; Title = $Title; Detail = $Detail; Fix = $Fix })
}
function Enc($s) { [System.Net.WebUtility]::HtmlEncode([string]$s) }

Write-Host ""
Write-Host "  2MRW Dozzle Watch" -ForegroundColor Magenta
Write-Host "  Dozzle is sniffing around your PC... (read-only, nothing gets changed)" -ForegroundColor Cyan
Write-Host ""

# ---------------------------------------------------------------- Antivirus
Write-Host "  [1/8] Checking antivirus..."
$mp = Get-MpComputerStatus
$avList = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct |
            Select-Object -ExpandProperty displayName)
$otherAv = @($avList | Where-Object { $_ -notmatch 'Defender' })
$defenderActive = ($mp -and $mp.AntivirusEnabled -and $mp.RealTimeProtectionEnabled)

if ($defenderActive) {
    Add-Result 'Antivirus' 'good' 'Microsoft Defender is on and watching' 'Real-time protection is scanning files as they arrive.' ''
} elseif ($otherAv.Count -gt 0) {
    Add-Result 'Antivirus' 'good' 'Another antivirus is in charge' ("Installed: " + ($otherAv -join ', ')) 'Keep it updated, and make sure its subscription has not quietly expired.'
} else {
    Add-Result 'Antivirus' 'bad' 'Real-time protection looks OFF' 'Nothing is actively scanning files as they land on this PC.' 'Open Windows Security > Virus & threat protection > Manage settings, and turn on Real-time protection.'
}

if ($defenderActive) {
    $sigAge = (New-TimeSpan -Start $mp.AntivirusSignatureLastUpdated -End (Get-Date)).Days
    if ($sigAge -le 3) {
        Add-Result 'Antivirus' 'good' 'Virus definitions are fresh' "Last updated $sigAge day(s) ago." ''
    } elseif ($sigAge -le 7) {
        Add-Result 'Antivirus' 'warn' 'Virus definitions are getting old' "Last updated $sigAge days ago." 'Windows Security > Virus & threat protection > Protection updates > Check for updates.'
    } else {
        Add-Result 'Antivirus' 'bad' 'Virus definitions are out of date' "Last updated $sigAge days ago, so newer threats may be missed." 'Windows Security > Virus & threat protection > Protection updates > Check for updates.'
    }

    if ($mp.IsTamperProtected) {
        Add-Result 'Antivirus' 'good' 'Tamper Protection is on' 'Malware cannot easily switch Defender off behind your back.' ''
    } else {
        Add-Result 'Antivirus' 'warn' 'Tamper Protection is off' 'Some malware tries to turn Defender off. Tamper Protection blocks that.' 'Windows Security > Virus & threat protection > Manage settings > turn on Tamper Protection.'
    }

    $scanAge = $mp.QuickScanAge
    if ($scanAge -ne $null -and $scanAge -lt 10000) {
        if ($scanAge -le 14) {
            Add-Result 'Antivirus' 'good' 'Recent scan found' "Last quick scan was $scanAge day(s) ago." ''
        } else {
            Add-Result 'Antivirus' 'warn' 'No recent scan' "Last quick scan was $scanAge days ago." 'Windows Security > Virus & threat protection > Quick scan.'
        }
    }

    # ------------------------------------------------------------ Ransomware
    $pref = Get-MpPreference
    if ($pref) {
        if ($pref.EnableControlledFolderAccess -eq 1) {
            Add-Result 'Ransomware' 'good' 'Ransomware protection is on' 'Controlled folder access guards Documents, Pictures and Desktop.' ''
        } else {
            Add-Result 'Ransomware' 'warn' 'Ransomware protection is off' 'Controlled folder access stops unknown apps from changing your personal files. It is off by default in Windows.' 'Windows Security > Virus & threat protection > Ransomware protection > turn on Controlled folder access. Heads-up: it can block some apps (games, editors) from saving until you allow them.'
        }
    }
}

# ---------------------------------------------------------------- Firewall
Write-Host "  [2/8] Checking firewall..."
$fw = @(Get-NetFirewallProfile)
$fwOther = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName FirewallProduct |
             Select-Object -ExpandProperty displayName)
if ($fw.Count -gt 0) {
    $off = @($fw | Where-Object { "$($_.Enabled)" -ne 'True' } | ForEach-Object { $_.Name })
    if ($off.Count -eq 0) {
        Add-Result 'Firewall' 'good' 'Firewall is on for every network' 'Domain, Private and Public profiles are all protected.' ''
    } elseif ($fwOther.Count -gt 0) {
        Add-Result 'Firewall' 'good' 'Another firewall is in charge' ("Installed: " + ($fwOther -join ', ')) ''
    } else {
        Add-Result 'Firewall' 'bad' ('Firewall is OFF for: ' + ($off -join ', ')) 'Other devices on the same network (think coffee-shop Wi-Fi) can reach this PC more easily.' 'Windows Security > Firewall & network protection > turn the firewall on for each network.'
    }
}

# ---------------------------------------------------------------- Windows itself
Write-Host "  [3/8] Checking Windows version and updates..."
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
if ($build -gt 0 -and $build -lt 22000) {
    Add-Result 'Windows' 'bad' 'This PC is running Windows 10' 'Windows 10 has reached end of support, so it no longer gets regular free security fixes.' 'Upgrade to Windows 11 if this PC supports it (Settings > Windows Update). If not, be extra careful and keep everything else updated.'
} elseif ($build -ge 22000) {
    Add-Result 'Windows' 'good' 'Running Windows 11' ($os.Caption + " (build $build)") ''
}

$hf = Get-HotFix | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1
if ($hf) {
    $upAge = (New-TimeSpan -Start $hf.InstalledOn -End (Get-Date)).Days
    if ($upAge -le 45) {
        Add-Result 'Windows' 'good' 'Windows updates are recent' "Last update installed $upAge day(s) ago." ''
    } else {
        Add-Result 'Windows' 'warn' 'Windows has not updated in a while' "Last update installed $upAge days ago." 'Settings > Windows Update > Check for updates, then restart.'
    }
}

$lua = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System').EnableLUA
if ($lua -eq 0) {
    Add-Result 'Windows' 'bad' 'User Account Control (UAC) is OFF' 'Programs can make system changes without asking you first.' 'Search "UAC" in Start > Change User Account Control settings > set it to the default level, then restart.'
} else {
    Add-Result 'Windows' 'good' 'User Account Control is on' 'Programs must ask before making system changes.' ''
}

# ---------------------------------------------------------------- Startup items
Write-Host "  [4/8] Listing programs that start with Windows..."
$startup = @(Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location)
$sus = @($startup | Where-Object { $_.Command -match '\\Temp\\|\\Downloads\\|\\AppData\\Local\\Temp' })
if ($sus.Count -gt 0) {
    Add-Result 'Startup' 'warn' "$($sus.Count) startup item(s) run from a Temp or Downloads folder" 'Real apps rarely launch from those folders. Malware often does.' 'Look at the highlighted rows below. If you do not recognize one, disable it in Task Manager > Startup apps and run a full scan.'
}
Add-Result 'Startup' 'info' "$($startup.Count) program(s) launch when Windows starts" 'See the full list below. Anything you do not recognize is worth a quick search.' ''

# ---------------------------------------------------------------- App updates
Write-Host "  [5/8] Checking for outdated apps (can take up to a minute)..."
$wingetText = ''
if (Get-Command winget -ErrorAction SilentlyContinue) {
    $job = Start-Job {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        winget upgrade --include-unknown --disable-interactivity 2>&1 | Out-String
    }
    if (Wait-Job $job -Timeout 90) { $wingetText = Receive-Job $job } else { Stop-Job $job; $wingetText = 'TIMEOUT' }
    Remove-Job $job -Force
    # strip spinner / progress-bar noise
    $wingetText = (($wingetText -split "`r?`n") | Where-Object {
        $_ -notmatch '^\s*[-\\|/]\s*$' -and $_ -notmatch '[\u2580-\u259F]' -and $_.Trim() -ne ''
    }) -join "`n"

    if ($wingetText -eq 'TIMEOUT') {
        Add-Result 'Apps' 'info' 'App update check timed out' 'winget took too long to answer.' 'Open Terminal and run: winget upgrade'
        $wingetText = ''
    } elseif ($wingetText -match '(\d+)\s+upgrades?\s+available') {
        $n = [int]$Matches[1]
        Add-Result 'Apps' 'warn' "$n app(s) have updates waiting" 'Old apps are one of the most common ways attackers get in.' 'Open Terminal and run: winget upgrade --all   (or update each app from its own menu). See the list below.'
    } elseif ($wingetText -match 'No (installed package|applicable upgrade)') {
        Add-Result 'Apps' 'good' 'Your apps are up to date' 'winget found no pending updates.' ''
    } else {
        Add-Result 'Apps' 'info' 'Could not read the app update list' 'winget may need to be opened once by hand to accept its terms.' 'Open Terminal and run: winget upgrade'
    }
} else {
    Add-Result 'Apps' 'info' 'App update checker not available' 'This PC does not have winget (App Installer).' 'Install "App Installer" from the Microsoft Store, then run Dozzle Watch again.'
}

# ---------------------------------------------------------------- Disk space
Write-Host "  [6/8] Checking disk space and junk files..."
foreach ($d in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')) {
    if (-not $d.Size) { continue }
    $pct = [math]::Round(100 * $d.FreeSpace / $d.Size)
    $freeTxt = '{0:N0} GB free of {1:N0} GB ({2}% free)' -f ($d.FreeSpace / 1GB), ($d.Size / 1GB), $pct
    if ($pct -lt 5) {
        Add-Result 'Storage' 'bad' "Drive $($d.DeviceID) is almost full" $freeTxt 'A nearly full drive can stop Windows and Defender from updating. Run "Run Dozzle Cleanup.bat", then move big files (videos, old projects) to another drive.'
    } elseif ($pct -lt 15) {
        Add-Result 'Storage' 'warn' "Drive $($d.DeviceID) is getting full" $freeTxt 'Run "Run Dozzle Cleanup.bat" to clear junk files, and move big files you do not need right now.'
    } else {
        Add-Result 'Storage' 'good' "Drive $($d.DeviceID) has room to breathe" $freeTxt ''
    }
}
$junkHelper = Join-Path $here 'DozzleJunk.ps1'
if (Test-Path $junkHelper) {
    . $junkHelper
    $junkTotal = 0; $junkParts = @()
    foreach ($c in @(Get-DozzleJunkCategories)) {
        $b = Measure-DozzleJunk $c
        $junkTotal += $b
        if ($b -ge 50MB) { $junkParts += ($c.Name + ' (' + (Format-Size $b) + ')') }
    }
    $junkDetail = 'Spread across temp files and caches.'
    if ($junkParts.Count -gt 0) { $junkDetail = 'Biggest: ' + ($junkParts -join ', ') }
    if ($junkTotal -ge 1GB) {
        Add-Result 'Cleanup' 'warn' ("About " + (Format-Size $junkTotal) + " of junk could be cleared") $junkDetail 'Double-click "Run Dozzle Cleanup.bat". It shows everything first and only deletes what you pick.'
    } else {
        Add-Result 'Cleanup' 'info' ("About " + (Format-Size $junkTotal) + " of junk files found") $junkDetail 'Not much to clean right now. "Run Dozzle Cleanup.bat" is there when you need it.'
    }
}

# ---------------------------------------------------------------- Build report
Write-Host "  [7/8] Writing your report..."
$scored = @($results | Where-Object { $_.Status -ne 'info' })
$good = @($scored | Where-Object { $_.Status -eq 'good' }).Count
$warn = @($scored | Where-Object { $_.Status -eq 'warn' }).Count
$bad  = @($scored | Where-Object { $_.Status -eq 'bad' }).Count
$total = [math]::Max($scored.Count, 1)
$score = [math]::Round(100 * $good / $total)

if ($bad -gt 0) {
    $mood = 'alert'
    $moodLine = "Grrr... I sniffed out $bad thing(s) that really need fixing. Start with the red ones - I will walk you through each one."
} elseif ($warn -gt 0) {
    $mood = 'curious'
    $moodLine = "Looking pretty good! I found $warn thing(s) that could be tighter. Want to knock them out together?"
} else {
    $mood = 'happy'
    $moodLine = 'Tail wags all around! Your PC looks well protected. Keep it up and check back once a month.'
}

$order = @{ 'bad' = 0; 'warn' = 1; 'good' = 2; 'info' = 3 }
$label = @{ 'bad' = 'Fix this'; 'warn' = 'Heads up'; 'good' = 'All good'; 'info' = 'FYI' }
$cards = ($results | Sort-Object { $order[$_.Status] } | ForEach-Object {
    $fixHtml = ''
    if ($_.Fix) { $fixHtml = '<p class="fix"><b>How to fix:</b> ' + (Enc $_.Fix) + '</p>' }
    '<div class="card s-' + $_.Status + '"><span class="badge">' + $label[$_.Status] + '</span>' +
    '<div class="area">' + (Enc $_.Area) + '</div><h3>' + (Enc $_.Title) + '</h3><p>' + (Enc $_.Detail) + '</p>' + $fixHtml + '</div>'
}) -join "`n"

$startupRows = ($startup | ForEach-Object {
    $cls = ''
    if ($_.Command -match '\\Temp\\|\\Downloads\\') { $cls = ' class="flag"' }
    $cmd = [string]$_.Command
    if ($cmd.Length -gt 140) { $cmd = $cmd.Substring(0, 140) + '...' }
    "<tr$cls><td>" + (Enc $_.Name) + '</td><td class="mono">' + (Enc $cmd) + '</td><td>' + (Enc $_.Location) + '</td></tr>'
}) -join "`n"
if (-not $startupRows) { $startupRows = '<tr><td colspan="3">No startup items found.</td></tr>' }

$wingetBlock = '<p class="muted">No app list available.</p>'
if ($wingetText) { $wingetBlock = '<pre>' + (Enc $wingetText) + '</pre>' }

$art = Join-Path $here 'dozzle.png'
if (Test-Path $art) {
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($art))
    $dozzle = '<img class="dozzle-img" alt="Dozzle" src="data:image/png;base64,' + $b64 + '">'
} else {
    $dozzle = '{{DOZZLE_SVG}}'
}

$template = @'
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>2MRW Dozzle Watch - Safety Checkup</title>
<style>
:root{--sky:#4995D9;--y:#FFC93C;--o:#FF8A3D;--r:#FF4F6D;--p:#8E5BD9;--ink:#1d2433;--soft:#f4f7fc}
*{box-sizing:border-box}body{margin:0;font-family:"Segoe UI",system-ui,sans-serif;color:var(--ink);background:var(--soft)}
header{background:var(--sky);color:#fff;padding:28px 20px 0;position:relative;overflow:hidden}
.trail{height:14px;display:flex;margin-top:22px}.trail i{flex:1}
.trail i:nth-child(1){background:var(--y)}.trail i:nth-child(2){background:var(--o)}.trail i:nth-child(3){background:var(--r)}.trail i:nth-child(4){background:var(--p)}
.wrap{max-width:980px;margin:0 auto}
.brand{font-weight:800;letter-spacing:.04em;font-size:14px;opacity:.9}
.hero{display:flex;gap:22px;align-items:center;flex-wrap:wrap}
.dozzle{width:170px;height:170px;flex:none}.dozzle-img{width:170px;height:170px;object-fit:contain}
.bubble{background:#fff;color:var(--ink);border-radius:20px;padding:18px 20px;flex:1;min-width:260px;position:relative;font-size:17px;line-height:1.45}
.bubble:before{content:"";position:absolute;left:-12px;top:40px;border:12px solid transparent;border-right-color:#fff;border-left:0}
.score{display:flex;gap:10px;margin-top:12px;flex-wrap:wrap}
.pill{border-radius:999px;padding:4px 12px;font-size:13px;font-weight:700}
.p-good{background:#dff5e6;color:#17663a}.p-warn{background:#fff2d1;color:#8a5a00}.p-bad{background:#ffe0e5;color:#a3122d}.p-score{background:var(--ink);color:#fff}
h1{margin:6px 0 18px;font-size:28px}
main{padding:24px 20px 60px}
h2{margin:34px 0 12px;font-size:20px}
.cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(290px,1fr));gap:14px}
.card{background:#fff;border-radius:16px;padding:16px 16px 14px;border-top:6px solid #ccc;box-shadow:0 1px 3px rgba(0,0,0,.06)}
.card h3{margin:4px 0 6px;font-size:16px}.card p{margin:4px 0;font-size:14px;line-height:1.45}
.area{font-size:12px;text-transform:uppercase;letter-spacing:.06em;color:#6b7280}
.badge{float:right;font-size:12px;font-weight:700;border-radius:999px;padding:2px 10px}
.s-good{border-top-color:#2fb36b}.s-good .badge{background:#dff5e6;color:#17663a}
.s-warn{border-top-color:var(--y)}.s-warn .badge{background:#fff2d1;color:#8a5a00}
.s-bad{border-top-color:var(--r)}.s-bad .badge{background:#ffe0e5;color:#a3122d}
.s-info{border-top-color:var(--sky)}.s-info .badge{background:#e1eefb;color:#1f5d98}
.fix{background:var(--soft);border-radius:10px;padding:8px 10px}
table{width:100%;border-collapse:collapse;background:#fff;border-radius:12px;overflow:hidden;font-size:13px}
th,td{text-align:left;padding:8px 10px;border-bottom:1px solid #eef1f6;vertical-align:top}th{background:#eef3fb}
tr.flag td{background:#fff2d1}.mono{font-family:Consolas,monospace;font-size:12px;word-break:break-all}
pre{background:#fff;border-radius:12px;padding:12px;overflow:auto;font-size:12px}
.muted{color:#6b7280}
.scam{background:#fff;border-radius:16px;padding:18px;box-shadow:0 1px 3px rgba(0,0,0,.06)}
textarea{width:100%;min-height:120px;border:2px solid #dbe3ef;border-radius:12px;padding:12px;font:inherit;resize:vertical}
button,.btn{background:var(--p);color:#fff;border:0;border-radius:999px;padding:10px 20px;font-weight:700;font-size:15px;cursor:pointer;text-decoration:none;display:inline-block;margin-top:10px}
.btn.alt{background:var(--sky)}
#verdict{margin-top:14px;display:none;border-radius:12px;padding:14px}
#verdict.high{background:#ffe0e5}#verdict.med{background:#fff2d1}#verdict.low{background:#dff5e6}
#verdict ul{margin:8px 0 0 18px;padding:0}
footer{text-align:center;color:#6b7280;font-size:12px;padding:20px}
.tools{display:flex;gap:8px;flex-wrap:wrap;margin:0 0 14px}
.tools button{margin:0;background:rgba(255,255,255,.2);border:2px solid #fff;font-size:14px;padding:6px 14px}
.tools button.on{background:#fff;color:var(--sky)}
body.big{font-size:20px}body.big .card h3{font-size:22px}body.big .card p,body.big .bubble,body.big details p,body.big li{font-size:19px}
body.big textarea{font-size:19px}
details{background:#fff;border-radius:14px;margin:8px 0;padding:12px 16px;box-shadow:0 1px 3px rgba(0,0,0,.06)}
details summary{font-weight:700;cursor:pointer;font-size:16px}details p,details li{font-size:15px;line-height:1.5}
.calm{background:#e1eefb;border-radius:14px;padding:14px 16px;margin-bottom:10px}
.promise{background:linear-gradient(90deg,#fff7df,#ffe9f0,#efe6fb);border-radius:16px;padding:16px 18px}
.promise li{margin:4px 0}
@media print{.tools,.scam,#checkBtn{display:none}header{background:#fff;color:var(--ink)}.card,details{break-inside:avoid;box-shadow:none;border:1px solid #ddd}details{display:block}details:not([open]) > *:not(summary){display:block}}
</style></head>
<body>
<header><div class="wrap">
  <div class="brand">2MRW VRSE &middot; DOZZLE WATCH</div>
  <h1>Your PC safety checkup</h1>
  <div class="tools">
    <button id="bigBtn">Bigger text</button>
    <button id="readBtn">Read it to me</button>
    <button id="printBtn">Print or save as PDF</button>
  </div>
  <div class="hero">
    <div class="dozzle mood-{{MOOD}}">{{DOZZLE}}</div>
    <div class="bubble">{{MOODLINE}}
      <div class="score">
        <span class="pill p-score">Safety score {{SCORE}}%</span>
        <span class="pill p-good">{{GOOD}} good</span>
        <span class="pill p-warn">{{WARN}} heads up</span>
        <span class="pill p-bad">{{BAD}} fix</span>
      </div>
    </div>
  </div>
</div><div class="trail"><i></i><i></i><i></i><i></i></div></header>

<main class="wrap">
  <h2>What Dozzle found</h2>
  <div class="cards">{{CARDS}}</div>

  <h2>Is this a scam? Ask Dozzle</h2>
  <div class="scam">
    <p class="muted">Paste a text, email or link you are unsure about. This check runs only on this page - nothing is sent anywhere. Do not click the link itself.</p>
    <textarea id="msg" placeholder="Example: USPS: Your package is on hold due to an incomplete address. Update within 24 hours: usps-redelivery-help.top/track"></textarea>
    <button id="checkBtn">Sniff it out</button>
    <div id="verdict"></div>
  </div>

  <h2>Was your email in a data leak?</h2>
  <div class="scam">
    <p>Companies get hacked, and lists of emails and passwords leak online. Check your email on Have I Been Pwned, a free and widely trusted site. You type your email there - Dozzle Watch never sees it.</p>
    <a class="btn" target="_blank" rel="noopener" href="https://haveibeenpwned.com/">Check my email</a>
    <p class="muted" style="margin-top:12px">If it shows up: change the password on that site, change it anywhere you reused it, and turn on two-step sign-in (a code from an app or text) for your email and bank first.</p>
  </div>

  <h2>I think I got scammed - what now?</h2>
  <div class="calm"><b>Take a breath. It is not your fault.</b> Scammers are professionals who fool smart people every day. Moving quickly and calmly can stop or limit the damage. Go through the steps that match what happened.</div>
  <details><summary>1. Stop all contact</summary>
    <p>Do not reply, call back, or send anything else - even if they threaten you or promise a refund. Hang up and block the number or sender. A second "recovery" caller offering to get your money back is usually the same scammer.</p></details>
  <details><summary>2. If you paid or shared bank or card info</summary>
    <p>Call your bank or card company right away using the number on the back of your card or in their official app - never a number from the message. Ask them to stop or reverse the payment and to watch or lock your account. Gift cards: call the company on the back of the card and ask them to freeze it. Crypto or wire transfers are hard to reverse, so report them fast.</p></details>
  <details><summary>3. If you gave out a password or a code</summary>
    <p>Change that password now, starting with your email account (whoever controls your email can reset everything else). Use a new password you have never used before. Turn on two-step sign-in. Check your email settings for forwarding rules you did not create.</p></details>
  <details><summary>4. If someone controlled your computer remotely</summary>
    <p>Unplug the internet or turn off Wi-Fi. Uninstall the remote tool they had you install (AnyDesk, TeamViewer, UltraViewer and similar). Run a full scan: Windows Security &gt; Virus &amp; threat protection &gt; Scan options &gt; Microsoft Defender Offline scan. Then change your passwords from a different, trusted device.</p></details>
  <details><summary>5. If they got your Social Security number or ID</summary>
    <p>Freeze your credit at all three bureaus - Equifax, Experian and TransUnion. It is free and stops anyone opening new accounts in your name. Then go to IdentityTheft.gov for a personal recovery plan.</p></details>
  <details><summary>6. Report it - it helps stop the next one</summary>
    <ul>
      <li><a href="https://reportfraud.ftc.gov/" target="_blank" rel="noopener">ReportFraud.ftc.gov</a> - the FTC, for any scam</li>
      <li><a href="https://www.ic3.gov/" target="_blank" rel="noopener">IC3.gov</a> - the FBI, for internet crime</li>
      <li><a href="https://www.identitytheft.gov/" target="_blank" rel="noopener">IdentityTheft.gov</a> - if your identity was stolen</li>
      <li>Forward scam texts to <b>7726</b> (spells SPAM) so your phone carrier can block them</li>
    </ul></details>
  <details><summary>7. Talk to a real person</summary>
    <p>The <b>AARP Fraud Watch Network Helpline, 877-908-3360</b>, is free for everyone (you do not need to be a member). Trained specialists help you figure out next steps, Monday to Friday, 8 a.m. to 8 p.m. Eastern. They also run free support groups. Telling someone you trust also helps - you do not have to handle this alone.</p></details>

  <h2>Dozzle's Promise</h2>
  <div class="promise"><ul>
    <li>Dozzle Watch is free. No ads. No upsells.</li>
    <li>Nothing about you or your PC is sent anywhere. Your report stays on your computer.</li>
    <li>The checkup only looks. It never changes anything unless you run Cleanup and choose what to clean.</li>
    <li>We will never sell data, and never ask for passwords, codes, crypto or payment.</li>
  </ul></div>

  <h2>Programs that start with Windows</h2>
  <table><tr><th>Name</th><th>Command</th><th>Where it is set</th></tr>{{STARTUP}}</table>

  <h2>Apps with updates waiting</h2>
  {{WINGET}}
</main>
<footer>2MRW Dozzle Watch prototype v0.6 &middot; Checked {{PCNAME}} on {{DATE}} &middot; Read-only: nothing on this PC was changed. Dozzle Watch works alongside your antivirus, it does not replace it.</footer>

<script>
// SCAM-START
var SHORTENERS = ['bit.ly','tinyurl.com','t.co','rb.gy','is.gd','cutt.ly','ow.ly','shorturl.at','tiny.cc','s.id','buff.ly','rebrand.ly','t.ly','qrco.de'];
var RISKY_TLDS = ['top','xyz','zip','mov','click','icu','buzz','rest','cam','sbs','cfd','live','info','online','site','support','vip','lol','monster','quest','cyou','bond','win','loan'];
var BRANDS = {
  paypal:['paypal.com'], amazon:['amazon.com','amazon.co.uk','amzn.to'], apple:['apple.com','icloud.com'],
  microsoft:['microsoft.com','live.com','office.com','outlook.com'], netflix:['netflix.com'],
  usps:['usps.com'], ups:['ups.com'], fedex:['fedex.com'], dhl:['dhl.com'], irs:['irs.gov'],
  chase:['chase.com'], wellsfargo:['wellsfargo.com'], bankofamerica:['bankofamerica.com'],
  coinbase:['coinbase.com'], venmo:['venmo.com'], cashapp:['cash.app'], walmart:['walmart.com'],
  costco:['costco.com'], ezpass:['e-zpassny.com','ezpassnj.com','e-zpassiag.com'], verizon:['verizon.com'],
  att:['att.com'], tmobile:['t-mobile.com'], facebook:['facebook.com'], instagram:['instagram.com'], google:['google.com']
};
var TEXT_RULES = [
  [/\b(urgent|immediately|within 24 hours|final notice|act now|pay now|last chance|expires? today)\b/i, 2, 'Pushes you to hurry. Scammers want you to act before you think.'],
  [/\b(suspend(ed)?|locked|disabled|unusual (sign-?in|activity)|verify your (account|identity))\b/i, 2, 'Threatens your account so you panic.'],
  [/gift ?cards?|itunes card|google play card|steam card/i, 3, 'Asks for gift cards. Real companies and agencies never ask for payment in gift cards.'],
  [/wire transfer|zelle|western union|bitcoin|crypto|usdt|seed phrase/i, 2, 'Mentions payment that is hard or impossible to get back.'],
  [/(you('ve| have)? won|winner|prize|lottery|claim your)/i, 2, 'Promises a prize you did not enter for.'],
  [/(package|parcel|shipment|delivery)[\s\S]{0,60}(held|hold|unable|failed|incomplete|redeliver|address|fee)/i, 3, 'Fake delivery problem. One of the most common scam texts going.'],
  [/\btoll\b|unpaid (balance|fee|invoice)|outstanding (balance|fee)/i, 2, 'Claims you owe a toll or fee.'],
  [/(verification|security|one[- ]time|login) code|\bOTP\b/i, 3, 'Mentions a code. Never share a code someone sends you - that is how accounts get stolen.'],
  [/password|social security|\bssn\b|bank (details|account)|card number|\bpin\b/i, 3, 'Asks for sensitive personal or bank info.'],
  [/\b(refund|overpaid|overcharged)\b/i, 1, 'Uses refund bait.'],
  [/(job|work from home|remote work)[\s\S]{0,40}(\$|per (day|hour)|earn)/i, 2, 'Too-good-to-be-true job offer.'],
  [/hi (mom|dad|mum)|new number|lost my phone/i, 3, '"New number" family impersonation trick.'],
  [/remote (access|support)|anydesk|teamviewer|ultraviewer|quick ?assist/i, 3, 'Asks you to let someone control your computer.'],
  [/(click|tap) (the |this |below )?link/i, 1, 'Pushes you to click a link.']
];
function baseDomain(h){
  var p = h.split('.'); var last2 = p.slice(-2).join('.');
  var twoPart = ['co.uk','com.au','co.nz','co.jp','com.br','co.in','com.mx'];
  if (p.length > 2 && twoPart.indexOf(last2) >= 0) return p.slice(-3).join('.');
  return last2;
}
function findLinks(text){
  var re = /(https?:\/\/[^\s<>"']+)|(\b(?:[a-z0-9-]+\.)+[a-z]{2,}(?:\/[^\s<>"']*)?)/gi, out = [], m;
  while ((m = re.exec(text)) !== null) {
    var s = m[0].replace(/[).,!?]+$/, '');
    var before = text.charAt(m.index - 1);
    if (before === '@') continue;                // skip email addresses
    if (!/[a-z]/i.test(s.split('/')[0].split('.').pop())) continue;
    out.push(s);
  }
  return out;
}
function checkLink(u, add){
  var url; try { url = new URL(/^https?:\/\//i.test(u) ? u : 'http://' + u); } catch(e){ return; }
  var host = url.hostname.toLowerCase(), base = baseDomain(host), tld = host.split('.').pop();
  var shown = host;
  if (SHORTENERS.indexOf(base) >= 0 || SHORTENERS.indexOf(host) >= 0) add(2, shown + ': a link shortener hides where it really goes.');
  if (/^\d{1,3}(\.\d{1,3}){3}$/.test(host)) add(3, shown + ': uses a bare number address instead of a real website name.');
  if (host.indexOf('xn--') >= 0) add(3, shown + ': uses look-alike letters that can imitate a real site.');
  if (RISKY_TLDS.indexOf(tld) >= 0) add(2, shown + ': ends in .' + tld + ', which scammers use a lot because it is cheap.');
  if (u.indexOf('@') >= 0) add(3, shown + ': has an @ trick that can hide the real destination.');
  if (/^http:\/\//i.test(u)) add(1, shown + ': is not using a secure (https) connection.');
  if ((base.split('.')[0].match(/-/g) || []).length >= 2) add(1, shown + ': has a long hyphenated name, common in fake sites.');
  if (host.split('.').length >= 5) add(1, shown + ': has an unusually long chain of sub-names.');
  var tokens = host.split(/[.-]/);
  for (var brand in BRANDS) {
    if (tokens.indexOf(brand) >= 0) {
      var legit = BRANDS[brand].some(function(d){ return host === d || host.slice(-(d.length + 1)) === '.' + d; });
      if (!legit) add(4, shown + ': uses the name "' + brand.toUpperCase() + '" but is NOT their real website.');
    }
  }
}
function analyze(text){
  var score = 0, reasons = [];
  function add(w, r){ score += w; reasons.push(r); }
  TEXT_RULES.forEach(function(rule){ if (rule[0].test(text)) add(rule[1], rule[2]); });
  var links = findLinks(text);
  links.forEach(function(l){ checkLink(l, add); });
  var level = score >= 5 ? 'high' : (score >= 2 ? 'med' : 'low');
  return { score: score, level: level, reasons: reasons, links: links };
}
// SCAM-END
function esc(s){ return s.replace(/[&<>"]/g, function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]; }); }
document.getElementById('checkBtn').onclick = function(){
  var text = document.getElementById('msg').value.trim(), v = document.getElementById('verdict');
  if (!text) return;
  var r = analyze(text);
  var head = {
    high: '<b>Dozzle\'s ears are up - this looks like a SCAM.</b> Do not click, reply, call back, or pay. Delete it, and if it claims to be a company, contact them using their official app or website.',
    med:  '<b>Dozzle is suspicious.</b> Some red flags here. Do not use the link or number in the message - go to the company\'s official app or site yourself.',
    low:  '<b>Dozzle did not sniff out obvious red flags.</b> That does not guarantee it is safe - if it asks for money, codes or logins, still double-check it yourself.'
  }[r.level];
  var list = r.reasons.length ? '<ul>' + r.reasons.map(function(x){ return '<li>' + esc(x) + '</li>'; }).join('') + '</ul>' : '';
  var vt = r.links.length ? '<a class="btn alt" target="_blank" rel="noopener" href="https://www.virustotal.com/gui/home/url">Get a second opinion on VirusTotal</a> <span class="muted">(paste the link there)</span>' : '';
  v.className = r.level; v.style.display = 'block'; v.innerHTML = head + list + vt;
};
// Comfort tools: bigger text, read aloud, print
document.getElementById('bigBtn').onclick = function(){
  document.body.classList.toggle('big'); this.classList.toggle('on');
  try { localStorage.setItem('dozzleBig', document.body.classList.contains('big') ? '1' : '0'); } catch(e){}
};
try { if (localStorage.getItem('dozzleBig') === '1') { document.body.classList.add('big'); document.getElementById('bigBtn').classList.add('on'); } } catch(e){}
document.getElementById('printBtn').onclick = function(){
  document.querySelectorAll('details').forEach(function(d){ d.open = true; }); window.print();
};
document.getElementById('readBtn').onclick = function(){
  var btn = this;
  if (!('speechSynthesis' in window)) { alert('Read-aloud is not available in this browser.'); return; }
  if (speechSynthesis.speaking) { speechSynthesis.cancel(); btn.classList.remove('on'); btn.textContent = 'Read it to me'; return; }
  var parts = [document.querySelector('.bubble').childNodes[0].textContent.trim()];
  document.querySelectorAll('.card.s-bad, .card.s-warn').forEach(function(c){
    parts.push(c.querySelector('h3').textContent + '. ' + Array.prototype.map.call(c.querySelectorAll('p'), function(p){ return p.textContent; }).join(' '));
  });
  if (parts.length === 1) parts.push('Everything Dozzle checked looks good.');
  var u = new SpeechSynthesisUtterance(parts.join('. '));
  u.rate = 0.92; u.pitch = 1.15;
  u.onend = function(){ btn.classList.remove('on'); btn.textContent = 'Read it to me'; };
  btn.classList.add('on'); btn.textContent = 'Stop reading';
  speechSynthesis.speak(u);
};
</script>
</body></html>
'@

$dozzleSvg = @'
<svg viewBox="0 0 200 200" width="170" height="170" xmlns="http://www.w3.org/2000/svg" aria-label="Dozzle">
  <circle cx="30" cy="40" r="3" fill="#FFC93C"/><circle cx="175" cy="30" r="2.5" fill="#FFC93C"/><circle cx="182" cy="120" r="2" fill="#fff"/><circle cx="16" cy="130" r="2" fill="#fff"/>
  <path d="M52 92 L40 22 L95 66 Z" fill="#E8742A"/><path d="M56 84 L50 40 L84 68 Z" fill="#FFD7B0"/>
  <path d="M138 64 C162 50 186 62 180 96 C176 122 158 132 148 120 C142 108 150 92 138 64 Z" fill="#C85A1E"/>
  <ellipse cx="100" cy="112" rx="64" ry="58" fill="#F39A3D"/>
  <ellipse cx="100" cy="140" rx="40" ry="28" fill="#FFE8CF"/>
  <path d="M100 58 l4 10 l10 4 l-10 4 l-4 10 l-4 -10 l-10 -4 l10 -4 Z" fill="#FFC93C"/>
  <ellipse cx="76" cy="108" rx="15" ry="17" fill="#fff"/><ellipse cx="124" cy="108" rx="15" ry="17" fill="#fff"/>
  <ellipse cx="78" cy="111" rx="9" ry="11" fill="#2a1b3d"/><ellipse cx="122" cy="111" rx="9" ry="11" fill="#2a1b3d"/>
  <circle cx="81" cy="106" r="3.5" fill="#fff"/><circle cx="125" cy="106" r="3.5" fill="#fff"/>
  <ellipse cx="100" cy="132" rx="9" ry="6.5" fill="#2a1b3d"/>
  <path d="M90 145 Q100 154 110 145" stroke="#2a1b3d" stroke-width="3" fill="none" stroke-linecap="round"/>
  <ellipse cx="58" cy="132" rx="9" ry="5" fill="#FF8FA3" opacity=".6"/><ellipse cx="142" cy="132" rx="9" ry="5" fill="#FF8FA3" opacity=".6"/>
</svg>
'@
$dozzle = $dozzle.Replace('{{DOZZLE_SVG}}', $dozzleSvg)

$html = $template.Replace('{{DOZZLE}}', $dozzle).Replace('{{MOOD}}', $mood).Replace('{{MOODLINE}}', (Enc $moodLine)).
    Replace('{{SCORE}}', [string]$score).Replace('{{GOOD}}', [string]$good).Replace('{{WARN}}', [string]$warn).
    Replace('{{BAD}}', [string]$bad).Replace('{{CARDS}}', $cards).Replace('{{STARTUP}}', $startupRows).
    Replace('{{WINGET}}', $wingetBlock).Replace('{{PCNAME}}', (Enc $env:COMPUTERNAME)).
    Replace('{{DATE}}', (Get-Date -Format 'MMMM d, yyyy h:mm tt'))

$dataDir = Join-Path $env:APPDATA 'DozzleWatch'
if (-not (Test-Path $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
[pscustomobject]@{ date = (Get-Date).ToString('yyyy-MM-dd'); good = $good; warn = $warn; bad = $bad; score = $score } |
    ConvertTo-Json | Set-Content -Path (Join-Path $dataDir 'last-checkup.json') -Encoding UTF8

$desktop = [Environment]::GetFolderPath('Desktop')
$out = Join-Path $desktop 'Dozzle Watch Report.html'
[IO.File]::WriteAllText($out, $html, (New-Object System.Text.UTF8Encoding $true))

Write-Host "  [8/8] Done! Opening your report..." -ForegroundColor Green
Write-Host "  Saved to: $out"
Start-Process $out
