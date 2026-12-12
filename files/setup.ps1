# Chomero FPS Sound Setup
# Installs Equalizer APO + Peace + ReaPlugs + LoudMax from their official sites,
# then copies the tuned FPS / Music presets. Programs are downloaded at install time
# (ReaPlugs' license does not allow redistributing it).
param(
    [string]$TestRoot,                                  # test only: write configs into this folder, no installs, no dialogs
    [ValidateSet('JD10', 'Generic')][string]$Headphone  # test only: skip the headphone question
)
$ErrorActionPreference = 'Stop'
$Here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Testing = [bool]$TestRoot
$Title   = 'Chomero FPS Sound Setup'

$Urls = @{
    EAPO     = 'https://sourceforge.net/projects/equalizerapo/files/1.4.2/EqualizerAPO-x64-1.4.2.exe/download'
    EAPOPage = 'https://sourceforge.net/projects/equalizerapo/files/'
    Peace    = 'https://sourceforge.net/projects/peace-equalizer-apo-extension/files/PeaceSetup.exe/download'
    PeacePage= 'https://sourceforge.net/projects/peace-equalizer-apo-extension/files/'
    Rea      = 'https://www.reaper.fm/reaplugs/reaplugs236_x64-install.exe'
    ReaPage  = 'https://www.reaper.fm/reaplugs/'
    Loud     = 'https://www.dropbox.com/scl/fi/32w2qx7qtr8d14bzzrnwr/LoudMax_v1_47_WIN_VST2.zip?rlkey=8nnbs9speatvm40fy9iax69kb&st=a1rfyis9&dl=1'
    LoudPage = 'https://loudmax.blogspot.com/'
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# ---------- run elevated, as a 64-bit process ----------
if (-not $Testing) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    $wow = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
    if (-not $isAdmin -or $wow) {
        $ps = Join-Path $env:WINDIR 'sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path $ps)) { $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe' }
        try {
            # WaitForExit, not -Wait: -Wait would also wait for Peace, which the elevated copy starts and leaves running
            $child = Start-Process $ps -Verb RunAs -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
            $child.WaitForExit()
        } catch {
            [void][System.Windows.Forms.MessageBox]::Show(
                'ต้องกด "Yes" ที่หน้าต่างขอสิทธิ์ผู้ดูแลระบบ (UAC) ถึงจะติดตั้งได้ ลองเปิดตัวติดตั้งใหม่อีกครั้งครับ', $Title)
        }
        exit
    }
}

# ---------- small UI ----------
$form = $null
if (-not $Testing) {
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $form = New-Object System.Windows.Forms.Form
    $form.Text = $Title
    $form.Size = New-Object System.Drawing.Size(680, 460)
    $form.StartPosition = 'CenterScreen'
    $icoPath = Join-Path $Here 'logo.ico'
    if (Test-Path $icoPath) { try { $form.Icon = New-Object System.Drawing.Icon($icoPath) } catch { } }
    $logBox = New-Object System.Windows.Forms.TextBox
    $logBox.Multiline = $true; $logBox.ReadOnly = $true; $logBox.ScrollBars = 'Vertical'; $logBox.Dock = 'Fill'
    $logBox.Font = New-Object System.Drawing.Font('Tahoma', 10)
    $form.Controls.Add($logBox)
    $script:busy = $true
    $form.add_FormClosing({ if ($script:busy) { $_.Cancel = $true } })
}
function Log([string]$t) {
    if ($Testing) { Write-Host $t; return }
    $logBox.AppendText($t + "`r`n"); [System.Windows.Forms.Application]::DoEvents()
}
function Ask([string]$t) {
    [System.Windows.Forms.MessageBox]::Show($form, $t, $Title, 'YesNo', 'Question') -eq 'Yes'
}
function Info([string]$t, [string]$icon = 'Information') {
    [void][System.Windows.Forms.MessageBox]::Show($form, $t, $Title, 'OK', $icon)
}
function Wait-Proc($p) {
    while (-not $p.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 150 }
}

$DlDir = Join-Path $env:TEMP 'ChomeroSetup'
function Get-File([string]$url, [string]$name, [string]$magic) {
    New-Item -ItemType Directory $DlDir -Force | Out-Null
    $out = Join-Path $DlDir $name
    if (Test-Path $out) { Remove-Item $out -Force }
    Log "   กำลังดาวน์โหลด $name ..."
    $curl = Join-Path $env:WINDIR 'System32\curl.exe'
    $p = Start-Process $curl -PassThru -WindowStyle Hidden -ArgumentList `
        "-L --fail --silent --retry 3 --connect-timeout 20 -A Wget/1.21 -o `"$out`" `"$url`""
    $null = $p.Handle
    Wait-Proc $p
    if ($p.ExitCode -ne 0 -or -not (Test-Path $out)) { return $null }
    $fs = [IO.File]::OpenRead($out); $b = New-Object byte[] 2; [void]$fs.Read($b, 0, 2); $fs.Close()
    if ([Text.Encoding]::ASCII.GetString($b) -ne $magic) { return $null }   # MZ = exe, PK = zip
    return $out
}
function Run-Installer([string]$path, [string]$arguments) {
    if ($arguments) { $p = Start-Process $path -PassThru -ArgumentList $arguments } else { $p = Start-Process $path -PassThru }
    $null = $p.Handle
    Wait-Proc $p
}
function Failed([string]$what, [string]$page) {
    Log "   !! ติดตั้ง $what ไม่สำเร็จ"
    if (Ask "ดาวน์โหลด/ติดตั้ง $what ไม่สำเร็จ (เน็ตหลุดหรือเว็บเปลี่ยนลิงก์)`r`n`r`nเปิดหน้าเว็บทางการให้โหลดเองไหม? ตัวติดตั้งจะทำขั้นต่อไปต่อให้") {
        Start-Process $page
    }
}

# ---------- ini helper (keeps Peace's own settings, only sets the keys we need) ----------
function Set-IniValues([string]$path, [hashtable]$vals) {
    $enc = [Text.Encoding]::Default
    $lines = @()
    if (Test-Path $path) {
        $bytes = [IO.File]::ReadAllBytes($path)
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = [Text.Encoding]::Unicode }
        $lines = ([IO.File]::ReadAllText($path, $enc).TrimEnd("`r", "`n")) -split "`r?`n"
    }
    $out = New-Object System.Collections.Generic.List[string]
    $seen = @{}; $inGen = $false; $hasGen = $false
    $addMissing = { foreach ($k in $vals.Keys) { if (-not $seen.ContainsKey($k)) { $out.Add("$k=$($vals[$k])"); $seen[$k] = 1 } } }
    foreach ($l in $lines) {
        if ($l -match '^\s*\[(.+)\]\s*$') {
            if ($inGen) { & $addMissing }
            $inGen = ($Matches[1] -eq 'General'); if ($inGen) { $hasGen = $true }
            $out.Add($l); continue
        }
        if ($inGen -and $l -match '^([^=]+)=' -and $vals.ContainsKey($Matches[1])) {
            $k = $Matches[1]; $out.Add("$k=$($vals[$k])"); $seen[$k] = 1; continue
        }
        $out.Add($l)
    }
    if ($inGen) { & $addMissing }
    if (-not $hasGen) {
        $head = New-Object System.Collections.Generic.List[string]
        $head.Add('[General]'); foreach ($k in $vals.Keys) { $head.Add("$k=$($vals[$k])") }
        $out.InsertRange(0, $head)
    }
    [IO.File]::WriteAllText($path, (($out -join "`r`n") + "`r`n"), $enc)
}

# ---------- locate things ----------
$ProgFiles = if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }
$VstDir    = Join-Path $ProgFiles 'VSTPlugins'
function Get-EapoDir {
    if ($Testing) { return $TestRoot }
    $k = Get-ItemProperty 'HKLM:\SOFTWARE\EqualizerAPO' -ErrorAction SilentlyContinue
    if ($k -and $k.InstallPath -and (Test-Path (Join-Path $k.InstallPath 'EqualizerAPO.dll'))) { return $k.InstallPath }
    $d = Join-Path $ProgFiles 'EqualizerAPO'
    if (Test-Path (Join-Path $d 'EqualizerAPO.dll')) { return $d }
    return $null
}
function Get-ReaDir {
    $d = Join-Path $VstDir 'ReaPlugs'
    if (Test-Path (Join-Path $d 'reaxcomp-standalone.dll')) { return $d }
    foreach ($root in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall') {
        $entries = @(Get-ChildItem $root -ErrorAction SilentlyContinue | Get-ItemProperty -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like 'ReaPlugs*' -and $_.UninstallString })
        foreach ($e in $entries) {
            $u = Split-Path -Parent ($e.UninstallString.Trim('"'))
            if (Test-Path (Join-Path $u 'reaxcomp-standalone.dll')) { return $u }
        }
    }
    return $null
}
$LoudPath = Join-Path $VstDir 'LoudMax64.dll'

# =====================================================================
if (-not $Testing) {
    $form.Show(); [System.Windows.Forms.Application]::DoEvents()
    $welcome = @(
        'ตัวติดตั้งนี้จะติดตั้งทุกอย่างให้ในครั้งเดียว:',
        '  1) Equalizer APO  - ตัวปรับเสียงของ Windows',
        '  2) Peace  - หน้าจอคุม EQ + ปุ่มสลับโหมด',
        '  3) ReaPlugs (ReaXcomp, ReaComp)  - ยกเสียงเท้า / กดเบสระเบิด',
        '  4) LoudMax  - กดเพดานเสียงปืน',
        '  5) ค่าเสียง FPS ที่จูนไว้ + โหมดฟังเพลง',
        '',
        'โปรแกรมทุกตัวดาวน์โหลดจากเว็บทางการ (ต้องต่อเน็ต) บางตัวจะเด้งหน้าติดตั้งของมันเองขึ้นมา ให้กด Next / I Agree ไปตามปกติ',
        '',
        'ตอนติดตั้ง Equalizer APO จะมีหน้าต่าง Configurator ให้ติ๊ก "อุปกรณ์ที่เสียบหูฟัง" (เช่น Speakers หรือ Headphones) แล้วกด OK',
        '',
        'เริ่มติดตั้งเลยไหม?') -join "`r`n"
    if (-not (Ask $welcome)) { $script:busy = $false; $form.Close(); exit }
}

if ($Headphone) { $jd10 = ($Headphone -eq 'JD10') }
else {
    $jd10 = Ask ("ใช้หูฟัง FiiO JD10 (หัวเสียบ 3.5 มม.) ใช่ไหม?`r`n`r`n" +
                 "Yes = ใช้ค่าที่จูนมาเฉพาะ JD10`r`n" +
                 "No  = ใช้ค่ากลางสำหรับหูฟังรุ่นอื่น (ยกเสียงเท้า/กดปืนเหมือนกัน แต่ไม่แก้โทนเฉพาะรุ่น)")
}
$eapoFresh = $false

if (-not $Testing) {
    # ---- 1. Equalizer APO ----
    Log '[1/5] Equalizer APO'
    if (Get-EapoDir) { Log '   มีอยู่แล้ว ข้าม' }
    else {
        $f = Get-File $Urls.EAPO 'EqualizerAPO-x64-1.4.2.exe' 'MZ'
        if (-not $f) { Failed 'Equalizer APO' $Urls.EAPOPage }
        else {
            Log '   เปิดหน้าติดตั้ง: กด Next ไปเรื่อยๆ แล้วติ๊กอุปกรณ์ที่เสียบหูฟังในหน้า Configurator'
            Run-Installer $f
            Get-Process DeviceSelector, Configurator -ErrorAction SilentlyContinue | ForEach-Object { Wait-Proc $_ }
            $eapoFresh = $true
        }
    }
    $eapo = Get-EapoDir
    if (-not $eapo) {
        $script:busy = $false
        Info 'ยังไม่พบ Equalizer APO ในเครื่อง ติดตั้ง Equalizer APO ให้เสร็จก่อน แล้วเปิดตัวติดตั้งนี้ใหม่อีกครั้งครับ' 'Warning'
        $form.Close(); exit
    }

    # ---- 2. ReaPlugs ----
    Log '[2/5] ReaPlugs'
    if (Get-ReaDir) { Log '   มีอยู่แล้ว ข้าม' }
    else {
        $f = Get-File $Urls.Rea 'reaplugs236_x64-install.exe' 'MZ'
        if (-not $f) { Failed 'ReaPlugs' $Urls.ReaPage }
        else {
            Log '   เปิดหน้าติดตั้ง: กด I Agree / Next / Install (โฟลเดอร์ตั้งไว้ให้แล้ว ไม่ต้องเปลี่ยน)'
            Run-Installer $f ('/D=' + (Join-Path $VstDir 'ReaPlugs'))
            if (-not (Get-ReaDir)) { Failed 'ReaPlugs' $Urls.ReaPage }
        }
    }

    # ---- 3. LoudMax ----
    Log '[3/5] LoudMax'
    if (Test-Path $LoudPath) { Log '   มีอยู่แล้ว ข้าม' }
    else {
        $z = Get-File $Urls.Loud 'LoudMax_WIN_VST2.zip' 'PK'
        $ok = $false
        if ($z) {
            $ex = Join-Path $DlDir 'LoudMax'
            if (Test-Path $ex) { Remove-Item $ex -Recurse -Force }
            Expand-Archive $z $ex -Force
            $dll = Get-ChildItem $ex -Recurse -Filter 'LoudMax64.dll' | Select-Object -First 1
            if ($dll) {
                New-Item -ItemType Directory $VstDir -Force | Out-Null
                Copy-Item $dll.FullName $LoudPath -Force; $ok = $true; Log '   ติดตั้งแล้ว'
            }
        }
        if (-not $ok) { Failed 'LoudMax' $Urls.LoudPage }
    }

    # ---- 4. Peace ----
    Log '[4/5] Peace'
    if (Test-Path (Join-Path $eapo 'config\Peace.exe')) { Log '   มีอยู่แล้ว ข้าม' }
    else {
        $f = Get-File $Urls.Peace 'PeaceSetup.exe' 'MZ'
        if (-not $f) { Failed 'Peace' $Urls.PeacePage }
        else {
            Log '   เปิดหน้าติดตั้ง Peace: กดติดตั้งตามปกติ (ถ้าถาม Overwrite config.txt? ให้กด Yes)'
            Run-Installer $f
        }
    }
} else {
    $eapo = Get-EapoDir
}

# ---- 5. Presets / config ----
Log '[5/5] ใส่ค่าเสียง FPS + โหมดฟังเพลง'
$cfg = Join-Path $eapo 'config'
New-Item -ItemType Directory $cfg -Force | Out-Null
if (-not $Testing) {
    $running = Get-Process -Name Peace -ErrorAction SilentlyContinue
    if ($running) {
        Log '   ปิด Peace ชั่วคราวเพื่อใส่ค่า'
        $running | Stop-Process -Force
        Start-Sleep -Seconds 1
    }
}
$stamp  = Get-Date -Format 'yyyyMMdd_HHmmss'
$backup = Join-Path $cfg "backup_before_ChomeroSetup_$stamp"
$presets = if ($jd10) { 'JD10_FPS_Soft.peace', 'JD10_Music.peace' } else { 'Generic_FPS.peace', 'Generic_Music.peace' }
$toBackup = @('config.txt', 'peace.txt', 'peace.ini', 'FPS_chain.txt') + $presets | Where-Object { Test-Path (Join-Path $cfg $_) }
if ($toBackup) {
    New-Item -ItemType Directory $backup -Force | Out-Null
    foreach ($f in $toBackup) { Copy-Item (Join-Path $cfg $f) $backup -Force }
    Log "   สำรองไฟล์เดิมไว้ที่ $backup"
}

# plugin chain, with the plugin paths of this PC
$chain = [IO.File]::ReadAllText((Join-Path $Here 'FPS_chain.txt'))
$rea = Get-ReaDir
if ($rea) { $chain = $chain.Replace('C:\Program Files\VSTPlugins\ReaPlugs', $rea) }
else { Log '   !! ยังไม่พบ ReaPlugs: ตัวยกเสียงเท้า/กดระเบิดจะยังไม่ทำงานจนกว่าจะติดตั้ง' }
$chain = $chain.Replace('C:\Program Files\VSTPlugins\LoudMax64.dll', $LoudPath)
if (-not (Test-Path $LoudPath)) { Log '   !! ยังไม่พบ LoudMax: ตัวกดเพดานเสียงปืนจะยังไม่ทำงานจนกว่าจะติดตั้ง' }
[IO.File]::WriteAllText((Join-Path $cfg 'FPS_chain.txt'), $chain)

foreach ($p in $presets) { Copy-Item (Join-Path $Here $p) $cfg -Force }
$peaceTxt = if ($jd10) { 'peace_JD10.txt' } else { 'peace_Generic.txt' }
Copy-Item (Join-Path $Here $peaceTxt) (Join-Path $cfg 'peace.txt') -Force
[IO.File]::WriteAllText((Join-Path $cfg 'config.txt'), "Include: peace.txt`r`n")
$sel = [IO.Path]::GetFileNameWithoutExtension($presets[0])
Set-IniValues (Join-Path $cfg 'peace.ini') @{ 'Selected Configuration' = $sel; 'OnOff' = '1'; 'Hotkey Combination' = '^!' }
Log "   ใส่ค่าแล้ว: $($presets -join ', ')  (เปิดโหมดเกมไว้ให้)"

if ($Testing) { Log 'TEST DONE'; exit }

# ---- Windows sound settings ----
$winSteps = @(
    'ตั้งค่าเสียงของ Windows (ทำครั้งเดียว):',
    '  1) ดับเบิลคลิกอุปกรณ์ที่เสียบหูฟัง',
    '  2) แท็บ Advanced: เลือก 24 bit, 48000 Hz',
    '  3) เอาติ๊กออกที่ "Allow applications to take exclusive control of this device"',
    '  4) แท็บ Enhancements (ถ้ามี): ติ๊ก "Disable all enhancements"',
    '  5) แท็บ Spatial sound (ถ้ามี): เลือก Off',
    '  แล้วกด OK',
    '',
    'เปิดหน้าตั้งค่าเสียงให้เลยไหม?') -join "`r`n"
if (Ask $winSteps) { Start-Process control.exe 'mmsys.cpl' }

$peaceExe = Join-Path $cfg 'Peace.exe'
if (Test-Path $peaceExe) { Start-Process $peaceExe -WorkingDirectory $cfg }

$script:busy = $false
$modeNames = if ($jd10) { 'JD10_FPS_Soft / JD10_Music' } else { 'Generic_FPS / Generic_Music' }
$done = @(
    'ติดตั้งเสร็จแล้ว!',
    '',
    "สลับโหมด ($modeNames):",
    '  Ctrl + Alt + 1 = โหมดเกม (ไอคอน Peace สีแดง)',
    '  Ctrl + Alt + 2 = โหมดฟังเพลง (ไอคอน Peace สีเขียว)',
    '',
    'ปุ่มลัดใช้ได้ตอนที่ Peace เปิดอยู่ (ไอคอนที่ถาดล่างขวา) ถ้าอยากให้เปิดเองทุกครั้งที่เปิดเครื่อง: Peace > Settings > Startup',
    '',
    'ปรับความดัง: ระบบนี้ยกเสียงเบาขึ้นมาก ตั้งเสียง Windows แค่พอได้ยินเสียงเท้าก็พอ') -join "`r`n"
Info $done
if ($eapoFresh) {
    if (Ask 'Equalizer APO เพิ่งติดตั้งใหม่ ต้องรีสตาร์ทเครื่อง 1 ครั้งเสียงถึงจะเริ่มทำงาน รีสตาร์ทตอนนี้เลยไหม?') {
        Start-Process shutdown.exe '/r /t 5'
    }
}
$form.Close()
