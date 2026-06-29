<#
  OtimizaRede.ps1  -  Manutencao de rede para Windows
  ---------------------------------------------------
  Seguro para rodar repetidamente. NAO faz reset de Winsock/TCP (isso e reparo
  unico, ja feito, e exige reboot).

  Uso:
    .\OtimizaRede.ps1            -> roda a manutencao agora
    .\OtimizaRede.ps1 -Install   -> agenda no Windows (logon + diario 12h)
    .\OtimizaRede.ps1 -Uninstall -> remove o agendamento
    .\OtimizaRede.ps1 -Revert    -> desfaz os ajustes (DNS->DHCP, USB suspend ON)

  O script se auto-eleva (pede UAC) quando rodado manualmente sem admin.
#>
param(
    [switch]$Install,
    [switch]$Uninstall,
    [switch]$Revert
)

# ===================== CONFIG (edite se quiser) =====================
$DnsServers = @('1.1.1.1','8.8.8.8')   # DNS confiaveis; esvazie @() p/ nao mexer
$PingAlvo   = '8.8.8.8'                 # alvo do teste de saude
$TaskName   = 'OtimizaRede'
# ====================================================================

$ErrorActionPreference = 'Continue'
$logPath = Join-Path $PSScriptRoot 'OtimizaRede.log'

function Log($msg) {
    $line = "{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}

# ---- Auto-elevacao (so quando rodado manualmente; tarefa agendada ja vem admin)
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $a = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"{0}"' -f $PSCommandPath))
    if ($Install)   { $a += '-Install' }
    if ($Uninstall) { $a += '-Uninstall' }
    if ($Revert)    { $a += '-Revert' }
    Start-Process powershell -Verb RunAs -ArgumentList $a
    return
}

# ---- Descobre o adaptador ativo (o que tem gateway IPv4)
function Get-AdaptadorAtivo {
    Get-NetIPConfiguration |
        Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } |
        Select-Object -First 1
}

# ============================ INSTALL ============================
if ($Install) {
    $arg = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $PSCommandPath
    $action  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
    $t1 = New-ScheduledTaskTrigger -AtLogOn
    $t2 = New-ScheduledTaskTrigger -Daily -At '12:00'
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" `
                 -RunLevel Highest -LogonType Interactive
    $set = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
           -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $t1,$t2 `
        -Principal $principal -Settings $set -Force | Out-Null
    Log "Tarefa agendada '$TaskName' criada (logon + diario 12:00)."
    Write-Host "`nPronto. Veja em: Agendador de Tarefas > Biblioteca > $TaskName" -ForegroundColor Green
    return
}

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Log "Tarefa agendada '$TaskName' removida."
    return
}

# ============================ REVERT ============================
if ($Revert) {
    $ad = Get-AdaptadorAtivo
    if ($ad) {
        Set-DnsClientServerAddress -InterfaceAlias $ad.InterfaceAlias -ResetServerAddresses
        Log "DNS de '$($ad.InterfaceAlias)' voltou para automatico (DHCP)."
    }
    powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1
    powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1
    powercfg /setactive SCHEME_CURRENT
    Log "USB Selective Suspend reativado (padrao)."
    return
}

# ============================ MANUTENCAO ============================
Log "==== Manutencao iniciada ===="
$ad = Get-AdaptadorAtivo
if (-not $ad) { Log "AVISO: nenhum adaptador com gateway ativo encontrado."; return }
$alias = $ad.InterfaceAlias
Log "Adaptador ativo: $alias"

# 1) DNS confiavel
if ($DnsServers.Count -gt 0) {
    Set-DnsClientServerAddress -InterfaceAlias $alias -ServerAddresses $DnsServers
    Log ("DNS definido: {0}" -f ($DnsServers -join ', '))
}

# 2) Limpa caches
ipconfig /flushdns | Out-Null
netsh interface ip delete arpcache | Out-Null
Log "Cache DNS e ARP limpos."

# 3) Auto-tuning TCP normal
netsh interface tcp set global autotuninglevel=normal | Out-Null
Log "TCP auto-tuning = normal."

# 4) USB Selective Suspend OFF (dongle USB nao dorme)
powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
powercfg /setactive SCHEME_CURRENT | Out-Null
Log "USB Selective Suspend desligado."

# 5) Nagle/delayed-ACK na interface ativa (GUID com chaves)
$guid  = (Get-NetAdapter -InterfaceAlias $alias).InterfaceGuid
$ifKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
if (Test-Path $ifKey) {
    New-ItemProperty -Path $ifKey -Name 'TcpAckFrequency' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -Path $ifKey -Name 'TCPNoDelay'      -PropertyType DWord -Value 1 -Force | Out-Null
    Log "TcpAckFrequency/TCPNoDelay aplicados ($guid)."
}

# 6) Teste de saude (latencia + perda)
$pings = Test-Connection -ComputerName $PingAlvo -Count 15 -ErrorAction SilentlyContinue
$recv  = @($pings).Count
$loss  = [math]::Round((1 - $recv/15) * 100)
$avg   = if ($recv) { [math]::Round((($pings | Measure-Object ResponseTime -Average).Average)) } else { 'N/A' }
Log ("SAUDE -> alvo={0}  media={1}ms  perda={2}%  ({3}/15 ok)" -f $PingAlvo, $avg, $loss, $recv)

# Mantem o log enxuto (ultimas 800 linhas)
$all = Get-Content $logPath -ErrorAction SilentlyContinue
if ($all.Count -gt 800) { $all[-800..-1] | Set-Content $logPath -Encoding UTF8 }

Log "==== Manutencao concluida ===="
