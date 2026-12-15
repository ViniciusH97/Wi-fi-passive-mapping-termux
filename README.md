# Wi-Fi Passive Mapping com Termux

Mapeamento de pontos de acesso (APs) Wi-Fi visíveis usando apenas o Android,
sem root: o script coleta SSID, BSSID, sinal e frequência dos APs ao redor,
junto com a localização e o horário, e grava tudo em JSON válido.

O script **não conecta** em nenhuma rede, não autentica, não quebra senha,
não faz deauth e não captura tráfego. Ele apenas lê o resultado do scan que o
próprio Android fornece via Termux:API. Ainda assim, "passivo" não significa
invisível: durante scans o Android pode emitir probe requests.

## Privacidade — leia antes de coletar

SSID, BSSID, GPS preciso e horário formam um registro de onde você esteve e
das redes ao redor, incluindo casa, vizinhos e empresas. Trate o resultado
bruto como dado sensível:

- Não publique nem compartilhe o JSON bruto.
- Para compartilhar, colete com `--sanitizar`: oculta o SSID, mascara o BSSID
  e arredonda o GPS para cerca de 1 km.
- Resultados `*.json` estão no `.gitignore` para não irem ao Git por acidente.
- Colete apenas onde você tem autorização e apague o que não for mais usar.

## Instalação

1. Instale o **Termux** e o **Termux:API** pelo [F-Droid](https://f-droid.org/)
   (as versões da Play Store são antigas e podem não funcionar com a API).
   Os dois apps precisam vir da mesma fonte para a integração funcionar.

   <img width="100" height="100" alt="Termux" src="https://github.com/user-attachments/assets/7422dde9-5a28-4ac0-b6f3-288f5eeb0f97" />

2. Abra o Termux, atualize os pacotes e instale as dependências:

   ```bash
   pkg update && pkg upgrade
   pkg install termux-api jq
   ```

3. Conceda ao Termux a permissão de **localização** nas configurações do
   Android. Sem ela, o Android retorna lista vazia de APs e nega o GPS.
4. Ligue o Wi-Fi e a localização do aparelho e teste:

   ```bash
   termux-wifi-scaninfo
   termux-location
   ```

## Uso

```bash
git clone https://github.com/ViniciusH97/Wi-fi-passive-mapping-termux.git
cd Wi-fi-passive-mapping-termux
chmod +x scanwf.sh

# Uma coleta, gravando em resultado.json
./scanwf.sh resultado

# Cinco coletas, a cada 30 segundos, já sanitizado para compartilhar
./scanwf.sh resultado --vezes 5 --intervalo 30 --sanitizar

# Sem GPS
./scanwf.sh resultado --sem-localizacao

./scanwf.sh --help
```

O arquivo de saída não é sobrescrito sem `--force`. Erros comuns (comando
ausente, Wi-Fi ou GPS desligados, permissão negada, limite de scans do
Android) são avisados com a causa provável, sem gerar arquivo quebrado.

## Exemplo de saída (sanitizado)

Veja [exemplo-sanitizado.json](exemplo-sanitizado.json):

```json
[{"wifi": [{"ssid": "[oculto]", "bssid": "aa:bb:cc:xx:xx:xx", "rssi": -50,
"frequency_mhz": 2437}], "location": {"latitude": -23.69, "longitude": -46.57,
"accuracy": 12.0, "provider": "gps"}, "date": "2026-12-15T10:55:00-03:00"}]
```

A data é gravada em ISO 8601 com fuso horário.

## Limitações

- O Android limita a frequência de scans Wi-Fi; coletas muito seguidas podem
  retornar a mesma lista ou lista vazia.
- A precisão do GPS e os campos retornados variam por aparelho e versão do
  Android.
- Sem permissão de localização, não há scan nem GPS — é uma restrição do
  Android, não do script.

## Testes

Os testes simulam os comandos `termux-*` e rodam em qualquer Linux com `jq`:

```bash
bash tests/run_tests.sh
```
