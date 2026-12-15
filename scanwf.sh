#!/bin/bash
# Mapeamento passivo de redes Wi-Fi com Termux:API (sem root).
# Coleta APs visíveis e localização e grava um JSON válido.
#
# Privacidade: SSID, BSSID, GPS preciso e horário identificam lugares e
# rotinas. Não publique o resultado bruto; use --sanitizar para compartilhar.
set -u

uso() {
    cat <<'EOF'
Uso: ./scanwf.sh <nome_sem_extensao> [opções]

Opções:
  -n, --vezes N        número de coletas (padrão: 1)
  -i, --intervalo SEG  espera entre coletas, em segundos (padrão: 30)
      --sem-localizacao  não coleta GPS (grava location: null)
      --sanitizar      oculta SSID, mascara BSSID e arredonda o GPS
      --force          sobrescreve o arquivo de saída se ele existir
  -h, --help           mostra esta ajuda

Exemplo:
  ./scanwf.sh resultado --vezes 5 --intervalo 30 --sanitizar
EOF
}

erro() {
    echo "Erro: $*" >&2
    exit 1
}

saida=""
vezes=1
intervalo=30
com_localizacao=1
sanitizar=0
force=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help) uso; exit 0 ;;
        -n|--vezes)
            [ "$#" -ge 2 ] || erro "opção $1 pede um número."
            vezes="$2"; shift 2 ;;
        -i|--intervalo)
            [ "$#" -ge 2 ] || erro "opção $1 pede um número."
            intervalo="$2"; shift 2 ;;
        --sem-localizacao) com_localizacao=0; shift ;;
        --sanitizar) sanitizar=1; shift ;;
        --force) force=1; shift ;;
        -*) erro "opção desconhecida: $1 (use --help)" ;;
        *)
            [ -z "$saida" ] || erro "informe apenas um nome de saída."
            saida="$1"; shift ;;
    esac
done

[ -n "$saida" ] || { uso >&2; exit 1; }
[[ "$vezes" =~ ^[0-9]+$ ]] && [ "$vezes" -ge 1 ] || erro "--vezes deve ser um inteiro a partir de 1."
[[ "$intervalo" =~ ^[0-9]+$ ]] || erro "--intervalo deve ser um inteiro em segundos."

arquivo_saida="${saida%.json}.json"
if [ -e "$arquivo_saida" ] && [ "$force" -ne 1 ]; then
    erro "$arquivo_saida já existe. Use outro nome ou --force para sobrescrever."
fi

for comando in jq termux-wifi-scaninfo; do
    command -v "$comando" >/dev/null 2>&1 || \
        erro "comando '$comando' não encontrado. No Termux: pkg install jq termux-api"
done
if [ "$com_localizacao" -eq 1 ]; then
    command -v termux-location >/dev/null 2>&1 || \
        erro "comando 'termux-location' não encontrado. No Termux: pkg install termux-api (e instale o app Termux:API)"
fi

temporario=$(mktemp)
trap 'rm -f "$temporario"' EXIT

# Filtros jq de sanitização, aplicados só com --sanitizar.
filtro_wifi='.'
filtro_local='.'
if [ "$sanitizar" -eq 1 ]; then
    filtro_wifi='map(
        (if .ssid then .ssid = "[oculto]" else . end)
        | (if .bssid then .bssid = ((.bssid | split(":")[0:3] | join(":")) + ":xx:xx:xx") else . end)
    )'
    filtro_local='if . == null then null else
        (if .latitude then .latitude = ((.latitude * 100 | round) / 100) else . end)
        | (if .longitude then .longitude = ((.longitude * 100 | round) / 100) else . end)
        | del(.altitude, .speed, .bearing)
    end'
fi

for ((i = 1; i <= vezes; i++)); do
    echo "[$i/$vezes] Coletando APs visíveis..."
    wifi=$(termux-wifi-scaninfo) || erro "termux-wifi-scaninfo falhou. Verifique se o Wi-Fi está ligado e se o Termux tem permissão de localização."
    echo "$wifi" | jq -e 'type == "array"' >/dev/null 2>&1 || \
        erro "resposta inesperada do termux-wifi-scaninfo (não é uma lista JSON). Wi-Fi ligado? Permissão de localização concedida?"
    total=$(echo "$wifi" | jq 'length')
    if [ "$total" -eq 0 ]; then
        echo "Aviso: nenhum AP retornado. Causas comuns: Wi-Fi desligado, localização desligada, permissão negada ou limite de scans do Android." >&2
    else
        echo "[$i/$vezes] $total AP(s) encontrado(s)."
    fi

    if [ "$com_localizacao" -eq 1 ]; then
        echo "[$i/$vezes] Coletando localização..."
        localizacao=$(termux-location) || erro "termux-location falhou. Verifique GPS ligado e permissão de localização, ou use --sem-localizacao."
        echo "$localizacao" | jq -e 'type == "object" and has("latitude")' >/dev/null 2>&1 || \
            erro "localização não obtida. Verifique GPS/permissão ou use --sem-localizacao."
    else
        localizacao='null'
    fi

    agora=$(date '+%Y-%m-%dT%H:%M:%S%:z')
    jq -n \
        --arg date "$agora" \
        --argjson wifi "$(echo "$wifi" | jq "$filtro_wifi")" \
        --argjson location "$(echo "$localizacao" | jq "$filtro_local")" \
        '{wifi: $wifi, location: $location, date: $date}' >> "$temporario" || \
        erro "falha ao montar a entrada JSON da coleta $i."

    if [ "$i" -lt "$vezes" ] && [ "$intervalo" -gt 0 ]; then
        echo "Aguardando ${intervalo}s para a próxima coleta..."
        sleep "$intervalo"
    fi
done

# jq -s monta o array final: o arquivo é sempre JSON válido, sem vírgula sobrando.
jq -s '.' "$temporario" > "$arquivo_saida" || erro "falha ao gravar $arquivo_saida."
echo "Concluído: $vezes coleta(s) gravada(s) em $arquivo_saida"
if [ "$sanitizar" -ne 1 ]; then
    echo "Aviso: o arquivo contém SSID, BSSID e GPS precisos. Não publique sem sanitizar (--sanitizar)."
fi
