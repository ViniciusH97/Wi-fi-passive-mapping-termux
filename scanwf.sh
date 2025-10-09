#!/bin/bash

red='\033[0;31m'
green='\033[0;32m'
nc='\033[0m'


input="$1"

if [[ "$input" == "--help" || -z "$input" ]]; then
    echo "Digite: scanwf.sh [nome_do_arquivo_sem_extensão]"
    exit 0
else
    output_file="${input}.json"
fi

echo "[" > "$output_file"

for i in $(seq 1 1); do
    echo -e "[${i}]${nc}"

    wifi=$(termux-wifi-scaninfo)
    echo -e "${red}${wifi}${nc}"

    location=$(termux-location)
    echo -e "[${i}] ${green}Location:${nc}"
    echo -e "${green}${location}${nc}"

    agora=$(date)
    echo -e "[${i}] Date: $agora"

    entry=$(jq -n \
        --arg date "$agora" \
        --slurpfile wifi <(echo "$wifi" | jq '.') \
        --slurpfile location <(echo "$location" | jq '.') \
        '{wifi: $wifi[0], location: $location[0], date: $date}')

    if [ "$i" -lt 10 ]; then
        echo "$entry," >> "$output_file"
    else
        echo "$entry" >> "$output_file"
    fi

    sleep 30
done

echo "]" >> "$output_file"
echo -e "${green}Finish."
