# install-autostart.ps1
# Legt eine Verknuepfung im Autostart an, die hamnet-presence.ps1 unsichtbar startet, und startet es sofort.
# Creates a startup shortcut that runs hamnet-presence.ps1 hidden, and starts it right away.
# Keine Admin-Rechte noetig / no admin rights required.
#
#   powershell -ExecutionPolicy Bypass -File install-autostart.ps1            # installieren / install
#   powershell -ExecutionPolicy Bypass -File install-autostart.ps1 -Remove    # entfernen / remove

param([switch]$Remove)

$script = Join-Path $PSScriptRoot 'hamnet-presence.ps1'
$lnk    = Join-Path ([Environment]::GetFolderPath('Startup')) 'HAMNET-Presence.lnk'

function Stop-Presence {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -match 'hamnet-presence\.ps1' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
}

if ($Remove) {
    Stop-Presence
    if (Test-Path $lnk) { Remove-Item $lnk }
    Write-Host 'Autostart entfernt / removed.'
    return
}

if (-not (Test-Path $script)) { throw "hamnet-presence.ps1 nicht gefunden / not found: $script" }

# conhost --headless: kein Fenster, auch wenn Windows Terminal Standard ist
# conhost --headless: no window, even when Windows Terminal is the default console
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$s.TargetPath       = Join-Path $env:WINDIR 'System32\conhost.exe'
$s.Arguments        = "--headless powershell.exe -ExecutionPolicy Bypass -File `"$script`""
$s.WorkingDirectory = $PSScriptRoot
$s.Save()

Stop-Presence
Start-Process -FilePath $s.TargetPath -ArgumentList $s.Arguments -WorkingDirectory $PSScriptRoot
Start-Sleep -Seconds 2
Write-Host "Autostart eingerichtet / installed: $lnk"
Write-Host 'MicroSIP: Settings > Directory of Users = http://localhost:8088/'
