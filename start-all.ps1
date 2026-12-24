#Requires -Version 5.1
<#
.SYNOPSIS
    Запускает Finance App целиком: backend + React + Angular + Blazor.

.DESCRIPTION
    Скрипт проверяет окружение (.NET SDK 10, Node.js 24.15+, npm, свободные порты),
    при необходимости устанавливает npm-зависимости, собирает .NET-проекты,
    запускает все сервисы в фоне и печатает адреса для открытия в браузере.

    Если что-то не так — скрипт понятно сообщает, что именно и как это исправить.

.PARAMETER OpenBrowser
    Дополнительно открыть три сайта в браузере по умолчанию.

.EXAMPLE
    .\start-all.ps1
    .\start-all.cmd
    .\start-all.ps1 -OpenBrowser
#>
[CmdletBinding()]
param(
    [switch]$OpenBrowser
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$Root       = Split-Path -Parent $MyInvocation.MyCommand.Path
$RunDir     = Join-Path $Root '.run'
$LogDir     = Join-Path $RunDir 'logs'
$PidFile    = Join-Path $RunDir 'pids.json'

$BackendDir = Join-Path $Root 'backend\FinanceApi'
$BlazorDir  = Join-Path $Root 'frontend-blazor'
$ReactDir   = Join-Path $Root 'frontend-react'
$AngularDir = Join-Path $Root 'frontend-angular'

# --------------------------------------------------------------------------- #
#  Вспомогательные функции вывода
# --------------------------------------------------------------------------- #
function Write-Banner {
    Write-Host ''
    Write-Host ('=' * 66) -ForegroundColor DarkCyan
    Write-Host '   FINANCE APP  —  запуск всех сервисов одной командой' -ForegroundColor Cyan
    Write-Host ('=' * 66) -ForegroundColor DarkCyan
}

function Write-Step {
    param([string]$Text)
    Write-Host ''
    Write-Host ('>> ' + $Text) -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Text)
    Write-Host ('  [OK] ' + $Text) -ForegroundColor Green
}

function Write-Info {
    param([string]$Text)
    Write-Host ('  [..] ' + $Text) -ForegroundColor Gray
}

function Write-Warn {
    param([string]$Text)
    Write-Host ('  [!]  ' + $Text) -ForegroundColor Yellow
}

function Stop-Script {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [string]$Details = '',
        [string]$Hint = ''
    )
    Write-Host ''
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host '   ЗАПУСК НЕ УДАЛСЯ' -ForegroundColor Red
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host ('   Причина: ' + $Title) -ForegroundColor Red
    if ($Details.Trim()) {
        Write-Host ''
        Write-Host '   Подробности:' -ForegroundColor Yellow
        foreach ($line in ($Details -split "`r?`n")) {
            if ($line.Trim()) { Write-Host ('     ' + $line) -ForegroundColor Gray }
        }
    }
    if ($Hint.Trim()) {
        Write-Host ''
        Write-Host '   Как исправить:' -ForegroundColor Yellow
        foreach ($line in ($Hint -split "`r?`n")) {
            if ($line.Trim()) { Write-Host ('     ' + $line) -ForegroundColor Cyan }
        }
    }
    Write-Host ''
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host ''
    exit 1
}

function Get-TextTail {
    param(
        [string]$Text = '',
        [int]$Lines = 20
    )
    if (-not $Text) { return '' }
    $clean = $Text -replace "`r", ''
    # убрать ANSI-цвета из логов Vite / Angular / .NET
    $clean = $clean -replace '\x1b\[[0-9;?]*[A-Za-z]', ''
    $nonEmpty = @($clean -split "`n" | Where-Object { $_.Trim() -ne '' })
    if ($nonEmpty.Count -le $Lines) { return ($nonEmpty -join "`n") }
    return (($nonEmpty | Select-Object -Last $Lines) -join "`n")
}

# --------------------------------------------------------------------------- #
#  Описание сервисов
# --------------------------------------------------------------------------- #
$services = @(
    [pscustomobject]@{
        Key       = 'backend'
        Name      = 'Backend API'
        Kind      = 'dotnet'
        Dir       = $BackendDir
        Args      = @('run', '--no-build')
        Command   = ''
        ManualCmd = 'dotnet run'
        Url       = 'http://localhost:5000'
        CheckUrl  = 'http://localhost:5000/api/categories'
        Port      = 5000
        OutLog    = (Join-Path $LogDir 'backend.out.log')
        ErrLog    = (Join-Path $LogDir 'backend.err.log')
        Pid       = 0
        Ready     = $false
        FailReason = ''
    },
    [pscustomobject]@{
        Key       = 'react'
        Name      = 'React'
        Kind      = 'npm'
        Dir       = $ReactDir
        Args      = @()
        Command   = 'npm run dev'
        ManualCmd = 'npm run dev'
        Url       = 'http://localhost:5173'
        CheckUrl  = 'http://localhost:5173/'
        Port      = 5173
        OutLog    = (Join-Path $LogDir 'react.out.log')
        ErrLog    = (Join-Path $LogDir 'react.err.log')
        Pid       = 0
        Ready     = $false
        FailReason = ''
    },
    [pscustomobject]@{
        Key       = 'angular'
        Name      = 'Angular'
        Kind      = 'npm'
        Dir       = $AngularDir
        Args      = @()
        Command   = 'npm start'
        ManualCmd = 'npm start'
        Url       = 'http://localhost:4200'
        CheckUrl  = 'http://localhost:4200/'
        Port      = 4200
        OutLog    = (Join-Path $LogDir 'angular.out.log')
        ErrLog    = (Join-Path $LogDir 'angular.err.log')
        Pid       = 0
        Ready     = $false
        FailReason = ''
    },
    [pscustomobject]@{
        Key       = 'blazor'
        Name      = 'Blazor'
        Kind      = 'dotnet'
        Dir       = $BlazorDir
        Args      = @('run', '--no-build')
        Command   = ''
        ManualCmd = 'dotnet run'
        Url       = 'http://localhost:5200'
        CheckUrl  = 'http://localhost:5200/'
        Port      = 5200
        OutLog    = (Join-Path $LogDir 'blazor.out.log')
        ErrLog    = (Join-Path $LogDir 'blazor.err.log')
        Pid       = 0
        Ready     = $false
        FailReason = ''
    }
)

# --------------------------------------------------------------------------- #
#  Вспомогательные функции проверок
# --------------------------------------------------------------------------- #
function Get-PortOwnerPid {
    param([int]$Port)
    $cmd = Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue
    if (-not $cmd) { return 0 }
    try {
        $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Stop | Select-Object -First 1
        if ($conn) { return [int]$conn.OwningProcess }
    } catch { }
    return 0
}

function Test-ServiceReady {
    param([string]$Url)
    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
        return ($response.StatusCode -ge 200 -and $response.StatusCode -lt 400)
    } catch {
        return $false
    }
}

function Get-ServiceLogTail {
    param($Service, [int]$Lines = 15)
    $chunks = @()
    foreach ($file in @($Service.OutLog, $Service.ErrLog)) {
        if (Test-Path $file) {
            $raw = Get-Content -Path $file -Raw -ErrorAction SilentlyContinue
            if ($raw) {
                $tail = Get-TextTail -Text $raw -Lines $Lines
                if ($tail) {
                    $chunks += ('[' + (Split-Path $file -Leaf) + ']' + "`n" + $tail)
                }
            }
        }
    }
    return ($chunks -join "`n")
}

function Stop-StartedServices {
    foreach ($s in $services) {
        if ($s.Pid -gt 0) {
            & taskkill.exe /PID $s.Pid /T /F 2>$null | Out-Null
            $s.Pid = 0
        }
    }
    Remove-Item -Path $PidFile -Force -ErrorAction SilentlyContinue
}

function Ensure-NpmDependencies {
    param(
        [string]$TitleName,
        [string]$Dir,
        [string]$MarkerRelative,
        [string]$MarkerLabel
    )
    $nodeModules = Join-Path $Dir 'node_modules'
    $marker = Join-Path $Dir $MarkerRelative

    if ((Test-Path $nodeModules) -and (Test-Path $marker)) {
        Write-Ok ("{0}: зависимости на месте ({1})" -f $TitleName, $MarkerLabel)
        return
    }

    if (Test-Path $nodeModules) {
        Write-Warn ("{0}: папка node_modules есть, но {1} не найден — переустанавливаю зависимости..." -f $TitleName, $MarkerLabel)
    } else {
        Write-Info ("{0}: зависимости не установлены — запускаю npm install (может занять 1–2 минуты)..." -f $TitleName)
    }

    Push-Location $Dir
    $installOutput = & $npmCmd.Source install --no-audit --no-fund --loglevel=error 2>&1 | Out-String
    $installCode = $LASTEXITCODE
    Pop-Location

    if ($installCode -ne 0) {
        Stop-Script `
            -Title ("Не удалось установить зависимости {0}: npm install завершился с ошибкой" -f $TitleName) `
            -Details (Get-TextTail -Text $installOutput -Lines 20) `
            -Hint ("Проверьте доступ в интернет и версию Node.js (нужна 24.15 или новее).`nМожно проверить вручную: cd `"{0}`" ; npm install" -f $Dir)
    }

    if (-not (Test-Path $marker)) {
        Stop-Script `
            -Title ("{0} не установлен после npm install ({1})" -f $MarkerLabel, $TitleName) `
            -Details ("Ожидался файл: {0}`nПохоже, нужный пакет отсутствует в package.json или зависимости установились не полностью." -f $marker) `
            -Hint ("Удалите папку `"{0}`" и запустите скрипт снова.`nЕсли ошибка повторится — проверьте package.json в папке `"{1}`"." -f $nodeModules, $Dir)
    }

    Write-Ok ("{0}: зависимости установлены ({1})" -f $TitleName, $MarkerLabel)
}

function Build-DotNetProject {
    param([string]$Name, [string]$ProjectFile)
    Write-Info ("Собираю {0}..." -f $Name)
    $buildOutput = & $dotnetCmd.Source build $ProjectFile --nologo -v:q 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        Stop-Script `
            -Title ("Ошибка сборки {0}" -f $Name) `
            -Details (Get-TextTail -Text $buildOutput -Lines 30) `
            -Hint ("Проверьте сообщения компилятора выше. Убедитесь, что установлен .NET SDK 10 и файлы проекта не повреждены.`nРучная проверка: dotnet build `"{0}`"" -f $ProjectFile)
    }
    Write-Ok ("{0}: сборка прошла успешно" -f $Name)
}

# --------------------------------------------------------------------------- #
#  Старт
# --------------------------------------------------------------------------- #
Write-Banner

# ---------- 1/4 Проверка окружения ---------- #
Write-Step '1/4  Проверка окружения'

foreach ($dir in @($BackendDir, $BlazorDir, $ReactDir, $AngularDir)) {
    if (-not (Test-Path $dir)) {
        Stop-Script `
            -Title ("Не найдена папка проекта: {0}" -f $dir) `
            -Details 'Скрипт должен лежать в корне проекта Finance App (рядом с папками backend, frontend-react, frontend-angular, frontend-blazor).' `
            -Hint 'Скопируйте start-all.ps1 в корень проекта или запустите его из правильного места.'
    }
}

# --- .NET SDK 10 ---
$dotnetCmd = Get-Command dotnet.exe -ErrorAction SilentlyContinue
if (-not $dotnetCmd) { $dotnetCmd = Get-Command dotnet -ErrorAction SilentlyContinue }
if (-not $dotnetCmd) {
    Stop-Script `
        -Title 'Не установлен .NET SDK 10 (команда dotnet не найдена)' `
        -Details 'Без .NET SDK 10 не получится запустить backend и Blazor.' `
        -Hint ("Установите .NET SDK 10:  winget install Microsoft.DotNet.SDK.10`nИли скачайте с https://dotnet.microsoft.com/download/dotnet/10.0`nПосле установки закройте и заново откройте терминал, затем повторите запуск.")
}

$installedSdks = @()
$sdkLines = & $dotnetCmd.Source --list-sdks 2>$null
foreach ($line in @($sdkLines)) {
    if ("$line" -match '^(\d+)\.(\d+)\.(\d+)') {
        $installedSdks += [version]("{0}.{1}.{2}" -f $Matches[1], $Matches[2], $Matches[3])
    }
}
$sdk10 = @($installedSdks | Where-Object { $_.Major -ge 10 } | Sort-Object -Descending | Select-Object -First 1)

if ($sdk10.Count -eq 0) {
    if ($installedSdks.Count -gt 0) {
        $found = ($installedSdks | ForEach-Object { $_.ToString() }) -join ', '
    } else {
        $found = 'ни одного SDK не найдено'
    }
    Stop-Script `
        -Title ("Нужен .NET SDK 10, а установлен: {0}" -f $found) `
        -Details 'Проекты backend и Blazor собраны под net10.0 и не соберутся на старой версии SDK.' `
        -Hint ("Установите .NET SDK 10:  winget install Microsoft.DotNet.SDK.10`nИли скачайте с https://dotnet.microsoft.com/download/dotnet/10.0`nПосле установки закройте и заново откройте терминал.")
} else {
    Write-Ok (".NET SDK {0}" -f $sdk10[0].ToString())
}

# --- Node.js 24.15+ ---
$nodeMin = [version]'24.15.0'
$nodeCmd = Get-Command node.exe -ErrorAction SilentlyContinue
if (-not $nodeCmd) { $nodeCmd = Get-Command node -ErrorAction SilentlyContinue }
if (-not $nodeCmd) {
    Stop-Script `
        -Title 'Не установлен Node.js (команда node не найдена)' `
        -Details 'Node.js нужен для работы двух фронтендов: React и Angular.' `
        -Hint ("Установите Node.js 24.15 или новее:  winget install OpenJS.NodeJS.LTS`nИли скачайте LTS-версию с https://nodejs.org`nПосле установки откройте новый терминал и повторите запуск.")
}

$nodeRaw = (& $nodeCmd.Source --version 2>$null | Select-Object -First 1)
$nodeVersion = $null
try { $nodeVersion = [version]("$nodeRaw".Trim().TrimStart('v')) } catch { $nodeVersion = $null }
if (-not $nodeVersion) {
    Stop-Script `
        -Title 'Не удалось определить версию Node.js' `
        -Details ("Команда 'node --version' вернула: {0}" -f "$nodeRaw") `
        -Hint ("Переустановите Node.js 24.15+:  winget install --force OpenJS.NodeJS.LTS`nИли скачайте с https://nodejs.org")
}
if ($nodeVersion -lt $nodeMin) {
    Stop-Script `
        -Title ("Устаревшая версия Node.js: установлена v{0}" -f $nodeVersion.ToString()) `
        -Details ("Нужна версия 24.15 или новее (README проекта). React и Angular на старой версии работать не будут.") `
        -Hint ("Обновите Node.js:  winget upgrade OpenJS.NodeJS.LTS`nИли скачайте новую LTS-версию с https://nodejs.org, установите и перезапустите терминал.")
}
Write-Ok ("Node.js v{0}" -f $nodeVersion.ToString())

# --- npm ---
$npmCmd = Get-Command npm.cmd -ErrorAction SilentlyContinue
if (-not $npmCmd) { $npmCmd = Get-Command npm -ErrorAction SilentlyContinue }
if (-not $npmCmd) {
    Stop-Script `
        -Title 'Не установлен npm' `
        -Details 'Команда npm не найдена, хотя Node.js установлен. Обычно npm ставится вместе с Node.js.' `
        -Hint ("Переустановите Node.js 24.15+ с https://nodejs.org (npm устанавливается по умолчанию).`nИли выполните: winget install --force OpenJS.NodeJS.LTS")
}
$npmRaw = (& $npmCmd.Source --version 2>$null | Select-Object -First 1)
Write-Ok ("npm {0}" -f ("$npmRaw".Trim()))

# --- Порты ---
$busyPorts = @()
foreach ($s in $services) {
    $ownerPid = Get-PortOwnerPid -Port $s.Port
    if ($ownerPid -gt 0) {
        $ownerName = 'неизвестный процесс'
        try {
            $ownerProc = Get-Process -Id $ownerPid -ErrorAction Stop
            $ownerName = $ownerProc.ProcessName
        } catch { }
        $busyPorts += [pscustomobject]@{ Service = $s; OwnerPid = $ownerPid; OwnerName = $ownerName }
    }
}
if ($busyPorts.Count -gt 0) {
    $lines = @()
    foreach ($b in $busyPorts) {
        $lines += ("Порт {0} ({1}) занят процессом {2} (PID {3})." -f $b.Service.Port, $b.Service.Name, $b.OwnerName, $b.OwnerPid)
    }
    Stop-Script `
        -Title 'Нужные порты уже заняты' `
        -Details (($lines -join "`n") + "`nСкорее всего, приложение уже запущено (или порт использует другая программа).") `
        -Hint ("Если Finance App уже запущен — остановите старый запуск: .\stop-all.cmd (или .\stop-all.ps1)`nЕсли порт занят другой программой — закройте её и повторите запуск.")
}
Write-Ok 'Порты 5000, 5173, 4200 и 5200 свободны'

# ---------- 2/4 Зависимости npm ---------- #
Write-Step '2/4  Проверка npm-зависимостей (React и Angular)'
Ensure-NpmDependencies -TitleName 'React' -Dir $ReactDir -MarkerRelative 'node_modules\vite\bin\vite.js' -MarkerLabel 'Vite'
Ensure-NpmDependencies -TitleName 'Angular' -Dir $AngularDir -MarkerRelative 'node_modules\@angular\cli\bin\ng.js' -MarkerLabel 'Angular CLI'

# ---------- 3/4 Сборка .NET ---------- #
Write-Step '3/4  Сборка backend и Blazor'
Build-DotNetProject -Name 'Backend (FinanceApi)' -ProjectFile (Join-Path $BackendDir 'FinanceApi.csproj')
Build-DotNetProject -Name 'Blazor (FinanceBlazor)' -ProjectFile (Join-Path $BlazorDir 'FinanceBlazor.csproj')

# ---------- 4/4 Запуск ---------- #
Write-Step '4/4  Запуск сервисов'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
if (Test-Path $PidFile) { Remove-Item -Path $PidFile -Force -ErrorAction SilentlyContinue }
foreach ($s in $services) {
    Remove-Item -Path $s.OutLog -Force -ErrorAction SilentlyContinue
    Remove-Item -Path $s.ErrLog -Force -ErrorAction SilentlyContinue
}

try {
    foreach ($s in $services) {
        if ($s.Kind -eq 'dotnet') {
            $proc = Start-Process -FilePath $dotnetCmd.Source -ArgumentList $s.Args -WorkingDirectory $s.Dir `
                -RedirectStandardOutput $s.OutLog -RedirectStandardError $s.ErrLog -WindowStyle Hidden -PassThru
        } else {
            $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', $s.Command) -WorkingDirectory $s.Dir `
                -RedirectStandardOutput $s.OutLog -RedirectStandardError $s.ErrLog -WindowStyle Hidden -PassThru
        }
        $s.Pid = [int]$proc.Id
        Write-Info ("{0}: процесс запущен (PID {1})" -f $s.Name, $s.Pid)
    }
} catch {
    Stop-StartedServices
    Stop-Script `
        -Title 'Не удалось запустить процесс одного из сервисов' `
        -Details ($_.Exception.Message) `
        -Hint ("Проверьте, что антивирус не блокирует запуск, и попробуйте ещё раз.`nЛоги: {0}" -f $LogDir)
}

$startedAt = Get-Date
$timeoutSeconds = 180
$failed = $null

while (((Get-Date) - $startedAt).TotalSeconds -lt $timeoutSeconds) {
    $pending = 0
    foreach ($s in $services) {
        if ($s.Ready) { continue }

        $alive = Get-Process -Id $s.Pid -ErrorAction SilentlyContinue
        if (-not $alive) {
            $s.FailReason = ("Процесс {0} (PID {1}) завершился до того, как сервис начал отвечать." -f $s.Name, $s.Pid)
            $failed = $s
            break
        }

        if (Test-ServiceReady -Url $s.CheckUrl) {
            $s.Ready = $true
            Write-Ok ("{0} запущен и отвечает: {1}" -f $s.Name, $s.Url)
        } else {
            $pending++
        }
    }
    if ($failed) { break }
    if ($pending -eq 0) { break }
    Start-Sleep -Milliseconds 900
}

if (-not $failed) {
    foreach ($s in $services) {
        if (-not $s.Ready) {
            $s.FailReason = ("Сервис не ответил по адресу {0} за {1} секунд (возможно, долгая сборка или ошибка запуска)." -f $s.CheckUrl, $timeoutSeconds)
            $failed = $s
            break
        }
    }
}

if ($failed) {
    $logTail = Get-ServiceLogTail -Service $failed -Lines 18
    $reason = $failed.FailReason
    $hint = ("Полные логи лежат в папке: {0}`nПопробуйте запустить проблемный сервис вручную: откройте папку {1} и выполните {2}" -f $LogDir, $failed.Dir, $failed.ManualCmd)

    if ($logTail -match 'EADDRINUSE|Address already in use|address already in use') {
        $reason = ("Порт {0} уже занят другим процессом ({1})." -f $failed.Port, $failed.Name)
        $hint = ("Остановите программу, которая занимает порт {0}, и повторите запуск.`nПоможет: .\stop-all.cmd, затем снова .\start-all.cmd" -f $failed.Port)
    } elseif ($logTail -match 'Cannot find module|ERR_MODULE_NOT_FOUND|MODULE_NOT_FOUND') {
        $reason = ("{0}: не найден один из npm-пакетов (повреждена или устарела папка node_modules)." -f $failed.Name)
        $hint = ("Удалите папку node_modules в {0} и запустите скрипт снова — он установит зависимости заново.`nВручную: удалить node_modules, затем cd `"{1}`" ; npm install" -f $failed.Name, $failed.Dir)
    }

    Stop-StartedServices

    Write-Host ''
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host '   ЗАПУСК НЕ УДАЛСЯ' -ForegroundColor Red
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host ('   Сервис:  ' + $failed.Name) -ForegroundColor Red
    Write-Host ('   Причина: ' + $reason) -ForegroundColor Red
    if ($logTail) {
        Write-Host ''
        Write-Host '   Последние строки лога:' -ForegroundColor Yellow
        foreach ($line in ($logTail -split "`r?`n")) {
            Write-Host ('     ' + $line) -ForegroundColor Gray
        }
    }
    Write-Host ''
    Write-Host '   Как исправить:' -ForegroundColor Yellow
    foreach ($line in ($hint -split "`r?`n")) {
        Write-Host ('     ' + $line) -ForegroundColor Cyan
    }
    Write-Host ''
    Write-Host ('   Остальные сервисы остановлены. Логи: ' + $LogDir) -ForegroundColor DarkGray
    Write-Host ('=' * 66) -ForegroundColor Red
    Write-Host ''
    exit 1
}

# ---------- Сохраняем PID-файл для stop-all.ps1 ---------- #
$pidEntries = @()
foreach ($s in $services) {
    $pidEntries += [pscustomobject]@{
        name = $s.Name
        key  = $s.Key
        pid  = $s.Pid
        port = $s.Port
        url  = $s.Url
    }
}
$pidJson = ConvertTo-Json -InputObject $pidEntries -Depth 3
[System.IO.File]::WriteAllText($PidFile, $pidJson, (New-Object System.Text.UTF8Encoding($false)))

# ---------- Красивый итог ---------- #
if ($OpenBrowser) {
    foreach ($site in @('http://localhost:5173', 'http://localhost:4200', 'http://localhost:5200')) {
        try { Start-Process $site } catch { }
    }
}

Write-Host ''
Write-Host ('=' * 66) -ForegroundColor Green
Write-Host '   ВСЁ ЗАПУЩЕНО!  Приложение работает.' -ForegroundColor Green
Write-Host ('=' * 66) -ForegroundColor Green
Write-Host ''
Write-Host '   Откройте в браузере (все три сайта используют одни и те же данные):' -ForegroundColor White
Write-Host ''
Write-Host '     React      ' -NoNewline -ForegroundColor White
Write-Host 'http://localhost:5173' -ForegroundColor Cyan
Write-Host '     Angular    ' -NoNewline -ForegroundColor White
Write-Host 'http://localhost:4200' -ForegroundColor Cyan
Write-Host '     Blazor     ' -NoNewline -ForegroundColor White
Write-Host 'http://localhost:5200' -ForegroundColor Cyan
Write-Host ''
Write-Host '   API (backend):' -ForegroundColor White
Write-Host '     http://localhost:5000/api/categories' -ForegroundColor Cyan
Write-Host '     http://localhost:5000/api/transactions' -ForegroundColor Cyan
Write-Host '     http://localhost:5000/api/summary' -ForegroundColor Cyan
Write-Host ''
Write-Host '   Данные:  backend\FinanceApi\data.json' -ForegroundColor DarkGray
Write-Host '   Логи:    .run\logs\' -ForegroundColor DarkGray
Write-Host '   Стоп:    .\stop-all.cmd  (или .\stop-all.ps1)' -ForegroundColor DarkGray
Write-Host ('=' * 66) -ForegroundColor Green
Write-Host ''
exit 0
