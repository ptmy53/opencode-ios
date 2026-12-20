#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$port = 4096
$cli = 'C:\Users\steph\AppData\Local\Programs\ai.opencode.desktop\opencode-cli.exe'
if (-not (Test-Path $cli)) {
    $cmd = Get-Command opencode -ErrorAction SilentlyContinue
    if (-not $cmd) {
        Write-Host 'opencode CLI bulunamadi. opencode-cli.exe yolunu bu betikte guncelleyin.' -ForegroundColor Red
        exit 1
    }
    $cli = $cmd.Source
}

# Sabit sunucu sifresi: ilk calistirmada uretilir, sonra ayni sifre kullanilir.
$passwordFile = Join-Path $PSScriptRoot 'opencode-password.txt'
if (-not (Test-Path $passwordFile)) {
    $bytes = New-Object byte[] 24
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $generated = [Convert]::ToBase64String($bytes).Replace('/', '_').Replace('+', '-').TrimEnd('=')
    Set-Content -Path $passwordFile -Value $generated -NoNewline
}
$env:OPENCODE_PASSWORD = (Get-Content $passwordFile -Raw).Trim()

$ip = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object {
        $_.IPAddress -notlike '127.*' -and
        $_.IPAddress -notlike '169.254.*' -and
        $_.InterfaceAlias -notmatch 'Loopback|vEthernet|VMware|VirtualBox|Docker|WSL|Hyper-V'
    } |
    Sort-Object { $_.InterfaceAlias -match 'Wi-Fi|Wireless|Ethernet' } -Descending |
    Select-Object -First 1 -ExpandProperty IPAddress

$ruleName = "OpenCode Phone (TCP $port)"
if (-not (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue)) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) {
        New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Protocol TCP `
            -LocalPort $port -Action Allow -Profile Private | Out-Null
        Write-Host 'Windows Firewall kurali eklendi (ozel aglar).' -ForegroundColor Green
    } else {
        Write-Host 'Firewall kurali yok. Yonetici PowerShellde su komutu calistirin:' -ForegroundColor Yellow
        Write-Host "  netsh advfirewall firewall add rule name=`"OpenCode Phone`" dir=in action=allow protocol=TCP localport=$port profile=private"
    }
}

Write-Host ''
Write-Host 'Telefondan (ayni Wi-Fi):' -ForegroundColor Cyan
Write-Host "  Adres : http://${ip}:$port" -ForegroundColor Cyan
Write-Host "  Sifre : $env:OPENCODE_PASSWORD" -ForegroundColor Cyan
Write-Host ''
Write-Host 'Durdurmak icin Ctrl+C' -ForegroundColor DarkGray
Write-Host ''

& $cli serve --hostname 0.0.0.0 --port $port
