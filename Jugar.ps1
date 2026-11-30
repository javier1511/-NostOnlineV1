param([switch]$Compatible,[switch]$Dev)
$ErrorActionPreference='Stop'
if ($Dev) {
    $juego=Join-Path $env:LOCALAPPDATA 'NostOnlineTools\Godot\Godot_v4.7.2-stable_win64.exe'
    $argumentos=@('--path',$PSScriptRoot)
} else {
    $base=Join-Path $PSScriptRoot 'windows_build'
    $latest=Join-Path $base 'latest-release.json'
    $juego=Join-Path $base 'NostOnline.exe'
    if (Test-Path -LiteralPath $latest) { $record=Get-Content -LiteralPath $latest -Raw | ConvertFrom-Json; $juego=Join-Path $base $record.exe }
    $argumentos=@()
}
if (!(Test-Path -LiteralPath $juego)) { throw 'Ejecuta BuildWindows.ps1 para generar NostOnline.exe.' }
if ($Compatible) { $argumentos+=@('--rendering-method','gl_compatibility') }
& $juego @argumentos
