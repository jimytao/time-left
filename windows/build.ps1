# Builds TimeLeft.exe in the repository root with the compiler that ships with Windows. Nothing to install.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$exe = Join-Path (Split-Path $root) 'TimeLeft.exe'
$fw = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$csc = "$fw\csc.exe"
$out = Join-Path $env:TEMP 'TimeLeftTests.exe'

& $csc /nologo /codepage:65001 /utf8output /target:exe "/out:$out" "$root\src\Countdown.cs" "$root\src\DragMath.cs" "$root\src\Native.cs" "$root\tests\CountdownTests.cs"
if ($LASTEXITCODE) { throw 'Tests did not compile' }
[Console]::OutputEncoding = [Text.Encoding]::UTF8
& $out
$result = $LASTEXITCODE
Remove-Item $out
if ($result) { throw 'Tests failed' }

$version = (Get-Content (Join-Path (Split-Path $root) 'VERSION')).Trim()
$info = Join-Path $env:TEMP 'TimeLeftVersion.cs'
Set-Content $info "[assembly: System.Reflection.AssemblyVersion(`"$version.0`")]"

$refs = @("$fw\WPF\PresentationFramework.dll", "$fw\WPF\PresentationCore.dll", "$fw\WPF\WindowsBase.dll", "$fw\System.Xaml.dll",
          "$fw\System.Runtime.Serialization.dll", "$fw\System.Xml.dll", "$fw\System.Windows.Forms.dll", "$fw\System.Drawing.dll") | ForEach-Object { "/reference:$_" }
$sources = Get-ChildItem "$root\src\*.cs" | ForEach-Object { $_.FullName }
& $csc /nologo /codepage:65001 /utf8output /optimize+ /platform:x64 /target:winexe "/out:$exe" `
    "/win32manifest:$root\src\app.manifest" "/win32icon:$root\src\app.ico" "/resource:$root\src\SettingsWindow.xaml,SettingsWindow.xaml" $refs $sources $info
$result = $LASTEXITCODE
Remove-Item $info
if ($result) { throw 'Build failed (quit the running app first)' }
Write-Host "Built $exe $version"
