# OtimizaRede

Kit de **manutenção de rede para Windows** — limpa caches, garante DNS confiável,
impede o adaptador USB de "dormir" e registra um log de saúde (latência + perda de
pacotes) a cada execução. Pode rodar manualmente ou **agendado** no Windows.

> Criado para resolver lag/jitter/perda de pacotes em jogos online (ex.: ping que
> dispara de 50ms para 700ms+, rubber-banding) num PC conectado por **Wi-Fi**.

## O que ele faz (idempotente e reversível)

| Ação | Por quê |
|------|---------|
| Define DNS confiável (`1.1.1.1` + `8.8.8.8`) no adaptador ativo | Remove DNS mortos que causam timeouts |
| Limpa cache DNS e ARP | Tira entradas velhas/erradas |
| Garante TCP auto-tuning = `normal` | Evita janela TCP travada |
| Desliga **USB Selective Suspend** | Impede dongle Wi-Fi USB de dormir e dropar pacotes |
| Aplica `TcpAckFrequency`/`TCPNoDelay` na interface ativa | Reduz delayed-ACK (jogo mais responsivo) |
| Registra latência + perda em `OtimizaRede.log` | Acompanhar se a rede piorou |

> **Não** faz `netsh winsock reset` / `netsh int ip reset`. Esses são reparo único
> que exige reboot — rode-os à mão se precisar, fora da rotina agendada.

## Como usar

Clique duas vezes (todos pedem UAC / privilégio de admin):

- **`1-Rodar-Agora.bat`** — executa a manutenção agora.
- **`2-Agendar-no-Windows.bat`** — cria tarefa agendada (no logon + todo dia 12h).
- **`3-Reverter.bat`** — desfaz os ajustes (DNS volta a automático, USB suspend liga).
- **`4-Remover-Agendamento.bat`** — remove a tarefa agendada.

Ou via PowerShell:

```powershell
.\OtimizaRede.ps1            # roda agora
.\OtimizaRede.ps1 -Install   # agenda
.\OtimizaRede.ps1 -Uninstall # remove agendamento
.\OtimizaRede.ps1 -Revert    # desfaz ajustes
```

## Configuração

Edite o bloco `CONFIG` no topo de `OtimizaRede.ps1`:

```powershell
$DnsServers = @('1.1.1.1','8.8.8.8')   # esvazie @() para não mexer no DNS
$PingAlvo   = '8.8.8.8'                 # alvo do teste de saúde
```

## Observações importantes

- Otimizar o **PC não conserta perda de pacotes de rádio (Wi-Fi 2.4GHz lotado)**.
  Se o `OtimizaRede.log` mostrar perda alta mesmo com a rede ociosa, a causa é o
  meio físico: troque o canal do roteador (2.4GHz → 1/6/11), use **5GHz**, ou ligue
  por **cabo / adaptador Powerline**.
- Não baixe (Steam/Epic) nem deixe streaming rodando enquanto joga — satura o uplink
  e causa *bufferbloat* (picos de latência).

## Segurança

Tudo é reversível (`-Revert`). O script só altera configurações padrão de rede do
Windows; não instala nada nem faz conexões além do teste de ping.

## Licença

MIT.
