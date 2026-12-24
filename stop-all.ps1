#Requires -Version 5.1
<#
.SYNOPSIS
    Останавливает все сервисы Finance App, запущенные через start-all.ps1.
#>
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$PidFile = Join-Path $Root '.run\pids.json'

Write-Host ''
Write-Host ('=' * 66) -ForegroundColor DarkCyan
Write-Host '   FINANCE APP  —  остановка сервисов' -ForegroundColor Cyan
Write-Host ('=' * 66) -ForegroundColor DarkCyan
Write-Host ''

$entries = @()
if (Test-Path $PidFile) {
    try {
        $raw = Get-Content -Path $PidFile -Raw -ErrorAction Stop
        if ($raw.Trim()) {
            $parsed = $raw | ConvertFrom-Json
            $entries = @($parsed)
        }
    } catch {
        Write-Warning ("Не удалось прочитать файл {0}: {1}" -f $PidFile, $_.Exception.Message)
    }
}

if ($entries.Count -eq 0) {
    Write-Host '   Запущенные сервисы не найдены (файл .run\pids.json отсутствует или пуст).' -ForegroundColor Yellow
    Write-Host '   Возможно, приложение уже остановлено.' -ForegroundColor DarkGray
    Write-Host ''
    exit 0
}

$stoppedCount = 0
foreach ($entry in $entries) {
    $procId = [int]$entry.pid
    $alive = Get-Process -Id $procId -ErrorAction SilentlyContinue
    if ($alive) {
        & taskkill.exe /PID $procId /T /F 2>$null | Out-Null
        Write-Host ('   [OK] Остановлен {0} (PID {1})' -f $entry.name, $procId) -ForegroundColor Green
        $stoppedCount++
    } else {
        Write-Host ('   [--] {0} уже не работает (PID {1})' -f $entry.name, $procId) -ForegroundColor DarkGray
    }
}

Remove-Item -Path $PidFile -Force -ErrorAction SilentlyContinue

Start-Sleep -Milliseconds 600

$busyPorts = @()
if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
    foreach ($port in 5000, 5173, 4200, 5200) {
        try {
            $conn = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction Stop | Select-Object -First 1
            if ($conn) { $busyPorts += $port }
        } catch { }
    }
}

Write-Host ''
if ($busyPorts.Count -eq 0) {
    Write-Host ('   Готово: сервисы остановлены, порты 5000, 5173, 4200 и 5200 свободны.') -ForegroundColor Green
    Write-Host ''
    exit 0
} else {
    Write-Host ('   Внимание: порты всё ещё заняты: ' + ($busyPorts -join ', ')) -ForegroundColor Yellow
    Write-Host '   Возможно, сервисы были запущены вручную (не через start-all.ps1) — закройте их окна или завершите процессы.' -ForegroundColor Yellow
    Write-Host ''
    exit 1
}
