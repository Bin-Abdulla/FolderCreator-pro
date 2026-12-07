# Runs inside the installer: removes every trace of the OLD Folder Creator
# (Python / AutoHotkey script versions) before the new one is installed.
# The NEW version in "Program Files\Folder Creator\" is never touched.
param([switch]$Silent)
$ErrorActionPreference = 'SilentlyContinue'
if ($Silent) { Start-Transcript -Path (Join-Path $env:TEMP 'FolderCreator-cleanup.log') -Force | Out-Null }
$removed = New-Object System.Collections.Generic.List[string]
function Done($what) { $removed.Add($what); Write-Host "  removed: $what" -ForegroundColor Green }
$newExe = '\Folder Creator\FolderCreator.exe'

Write-Host ""
Write-Host "Removing the old Folder Creator..." -ForegroundColor Cyan
Write-Host ""

# 1) Stop old copies that are still running
Get-CimInstance Win32_Process | Where-Object {
    $cl = [string]$_.CommandLine; $ep = [string]$_.ExecutablePath
    (($_.Name -in 'python.exe','pythonw.exe') -and $cl -like '*FolderCreator*') -or
    ($_.Name -like 'AutoHotkey*' -and ($cl -like '*FolderCreator*' -or $cl -like '*hotkey.ahk*')) -or
    ($_.Name -eq 'FolderCreator.exe' -and $ep -notlike "*$newExe")
} | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force
    Done "running process $($_.Name) (pid $($_.ProcessId))"
}
Start-Sleep -Milliseconds 800

# 2) Run the old installer's uninstaller, then delete its folder
foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
    if (-not $pf) { continue }
    $old = Join-Path $pf 'FolderCreator'
    if (Test-Path $old) {
        $un = Get-ChildItem $old -Filter 'unins*.exe' | Select-Object -First 1
        if ($un) {
            Start-Process $un.FullName -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait
            for ($i = 0; $i -lt 20 -and (Test-Path $un.FullName); $i++) { Start-Sleep 1 }
        }
        Remove-Item $old -Recurse -Force
        if (-not (Test-Path $old)) { Done $old }
    }
}

# 3) Old app data (install.bat version: app.py, config.json, hotkey.ahk)
$appData = Join-Path $env:LOCALAPPDATA 'FolderCreator'
if (Test-Path $appData) { Remove-Item $appData -Recurse -Force; if (-not (Test-Path $appData)) { Done $appData } }

# 4) Old build folder on the Desktop (Desktop\FolderCreator with app.py / dist / build)
$desk = [Environment]::GetFolderPath('Desktop')
$build = Join-Path $desk 'FolderCreator'
if (Test-Path $build) { Remove-Item $build -Recurse -Force; if (-not (Test-Path $build)) { Done $build } }

# 5) Old shortcuts that point to Python or the old locations
$sh = New-Object -ComObject WScript.Shell
$places = @($desk, [Environment]::GetFolderPath('CommonDesktopDirectory'),
            [Environment]::GetFolderPath('Programs'), [Environment]::GetFolderPath('CommonPrograms'),
            [Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup'))
foreach ($p in $places) {
    if (-not $p -or -not (Test-Path $p)) { continue }
    Get-ChildItem $p -Recurse -Include '*.lnk' | ForEach-Object {
        $t = $sh.CreateShortcut($_.FullName)
        $all = "$($t.TargetPath) $($t.Arguments)"
        if ($all -like '*FolderCreator*' -and $all -notlike "*$newExe*") { Remove-Item $_.FullName -Force; Done $_.FullName }
    }
}
# old scripts dropped straight into the Startup folder
foreach ($p in @([Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup'))) {
    Get-ChildItem $p -Include 'FolderCreator*.ahk','FolderCreator*.py','FolderCreator*.bat' -Recurse | ForEach-Object { Remove-Item $_.FullName -Force; Done $_.FullName }
}

# 6) Old "start with Windows" entry (keeps the new one)
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$val = (Get-ItemProperty $run).FolderCreator
if ($val -and $val -notlike "*$newExe*") { Remove-ItemProperty $run -Name FolderCreator -Force; Done "startup entry ($val)" }

# 7) Old hotkey file the AutoHotkey version left in Temp
Get-ChildItem $env:TEMP -Filter 'hotkey.ahk' | ForEach-Object { Remove-Item $_.FullName -Force; Done $_.FullName }

Write-Host ""
if ($removed.Count -eq 0) {
    Write-Host "Nothing from the old version was found. You're clean." -ForegroundColor Yellow
} else {
    Write-Host "Done. Removed $($removed.Count) item(s) from the old version." -ForegroundColor Cyan
}
if (Test-Path "$env:ProgramFiles$newExe") {
    Write-Host "The new Folder Creator is installed and was left as is." -ForegroundColor Cyan
}
if (-not $Silent) { Write-Host ""; Read-Host "Press Enter to close" }
