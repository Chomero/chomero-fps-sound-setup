# Rebuilds "Chomero FPS Sound Setup.exe" from the files in ..\files using Windows' built-in IExpress.
# Run build.cmd after changing anything in ..\files (for example after re-tuning FPS_chain.txt).
$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$src    = Join-Path $root 'files'
$target = Join-Path $root 'Chomero FPS Sound Setup.exe'
$final  = Join-Path $root 'Chomero FPS Sound Setup.exe'
# logo.png (in the main folder) -> files\logo.ico: exe icon + installer window icon
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'IconTools.cs'))) -ReferencedAssemblies System.Drawing
$logo = Join-Path $root 'logo.png'
if (Test-Path $logo) { [ChomeroIcon]::MakeIco($logo, (Join-Path $src 'logo.ico')); 'icon made from logo.png' }
# IExpress/makecab break on paths with spaces: stage in a space-free temp folder
$stage  = Join-Path ([IO.Path]::GetTempPath()) 'chomero_fps_build'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory "$stage\src" -Force | Out-Null
Copy-Item (Join-Path $src '*') "$stage\src" -Force
$src    = "$stage\src"
$target = "$stage\ChomeroFPSSoundSetup.exe"
$files  = @(Get-ChildItem $src -File | Sort-Object Name)

$sed = New-Object System.Collections.Generic.List[string]
$sed.AddRange([string[]]@(
    '[Version]', 'Class=IEXPRESS', 'SEDVersion=3',
    '[Options]', 'PackagePurpose=InstallApp', 'ShowInstallProgramWindow=1', 'HideExtractAnimation=1',
    'UseLongFileName=1', 'InsideCompressed=0', 'CAB_FixedSize=0', 'CAB_ResvCodeSigning=0', 'RebootMode=N',
    'InstallPrompt=%InstallPrompt%', 'DisplayLicense=%DisplayLicense%', 'FinishMessage=%FinishMessage%',
    'TargetName=%TargetName%', 'FriendlyName=%FriendlyName%', 'AppLaunched=%AppLaunched%',
    'PostInstallCmd=%PostInstallCmd%', 'AdminQuietInstCmd=%AdminQuietInstCmd%',
    'UserQuietInstCmd=%UserQuietInstCmd%', 'SourceFiles=SourceFiles',
    '[Strings]', 'InstallPrompt=', 'DisplayLicense=', 'FinishMessage=',
    "TargetName=$target", 'FriendlyName=Chomero FPS Sound Setup',
    'AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File setup.ps1',
    'PostInstallCmd=<None>', 'AdminQuietInstCmd=', 'UserQuietInstCmd='))
for ($i = 0; $i -lt $files.Count; $i++) { $sed.Add("FILE$i=`"$($files[$i].Name)`"") }
$sed.Add('[SourceFiles]'); $sed.Add("SourceFiles0=$src\"); $sed.Add('[SourceFiles0]')
for ($i = 0; $i -lt $files.Count; $i++) { $sed.Add("%FILE$i%=") }

$sedPath = "$stage\setup.sed"
[IO.File]::WriteAllLines($sedPath, $sed, [Text.Encoding]::Default)
$p = Start-Process (Join-Path $env:WINDIR 'System32\iexpress.exe') -ArgumentList "/N /Q $sedPath" -Wait -PassThru
if (-not (Test-Path $target)) { throw "IExpress failed (exit $($p.ExitCode))" }
if (Test-Path "$src\logo.ico") { 'exe icon: ' + [ChomeroIcon]::SetExeIcon($target, "$src\logo.ico") }
Copy-Item $target $final -Force
Remove-Item $stage -Recurse -Force
"built: $final ($([math]::Round((Get-Item $final).Length / 1KB)) KB, $($files.Count) files)"
