#!/bin/bash
# Testes do scanwf.sh com comandos termux-* simulados (não precisa de Android).
# Requer jq. Uso: bash tests/run_tests.sh
set -u

RAIZ=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
falhas=0

mkdir -p "$tmp/bin" "$tmp/trabalho"
cat > "$tmp/bin/termux-wifi-scaninfo" <<'EOF'
#!/bin/bash
echo '[{"ssid":"RedeCasa","bssid":"aa:bb:cc:dd:ee:ff","rssi":-50,"frequency_mhz":2437}]'
EOF
cat > "$tmp/bin/termux-location" <<'EOF'
#!/bin/bash
echo '{"latitude":-23.69391,"longitude":-46.56501,"altitude":760.0,"accuracy":12.0,"provider":"gps"}'
EOF
chmod +x "$tmp/bin/termux-wifi-scaninfo" "$tmp/bin/termux-location"
export PATH="$tmp/bin:$PATH"
cd "$tmp/trabalho" || exit 1

verificar() { # verificar <descricao> <condicao...>
    local descricao="$1"
    shift
    if "$@"; then
        echo "ok - $descricao"
    else
        echo "FALHOU - $descricao"
        falhas=$((falhas + 1))
    fi
}

# Coleta simples gera JSON válido com 1 entrada e data ISO 8601 com fuso.
bash "$RAIZ/scanwf.sh" resultado >/dev/null
verificar "JSON válido" jq -e 'type == "array" and length == 1' resultado.json
verificar "data ISO 8601" jq -e '.[0].date | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}[+-][0-9]{2}:[0-9]{2}$")' resultado.json

# Não sobrescreve sem --force.
if bash "$RAIZ/scanwf.sh" resultado >/dev/null 2>&1; then
    echo "FALHOU - sobrescrita sem --force deveria ser recusada"
    falhas=$((falhas + 1))
else
    echo "ok - recusa sobrescrever sem --force"
fi

# Sanitização oculta SSID, mascara BSSID e arredonda GPS.
bash "$RAIZ/scanwf.sh" limpo --sanitizar >/dev/null
verificar "SSID oculto" jq -e '.[0].wifi[0].ssid == "[oculto]"' limpo.json
verificar "BSSID mascarado" jq -e '.[0].wifi[0].bssid == "aa:bb:cc:xx:xx:xx"' limpo.json
verificar "GPS arredondado" jq -e '.[0].location.latitude == -23.69 and (.[0].location | has("altitude") | not)' limpo.json

# Duas coletas sem espera geram array com 2 entradas.
bash "$RAIZ/scanwf.sh" duas --vezes 2 --intervalo 0 --sem-localizacao >/dev/null
verificar "duas coletas" jq -e 'length == 2 and .[0].location == null' duas.json

# Scan vazio avisa, mas ainda gera JSON válido.
cat > "$tmp/bin/termux-wifi-scaninfo" <<'EOF'
#!/bin/bash
echo '[]'
EOF
chmod +x "$tmp/bin/termux-wifi-scaninfo"
bash "$RAIZ/scanwf.sh" vazio --sem-localizacao >/dev/null 2>"$tmp/aviso.txt"
verificar "scan vazio gera JSON válido" jq -e '.[0].wifi == []' vazio.json
verificar "scan vazio avisa" grep -q "nenhum AP" "$tmp/aviso.txt"

if [ "$falhas" -ne 0 ]; then
    echo "$falhas teste(s) falharam."
    exit 1
fi
echo "Todos os testes passaram."
