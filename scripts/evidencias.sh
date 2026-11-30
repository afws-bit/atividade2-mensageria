#!/usr/bin/env bash
# Passo 5 automatizado: grava os logs em evidencias/. Requer ElasticMQ rodando e a fila criada.
# Uso: bash scripts/evidencias.sh
set -u
cd "$(dirname "$0")/.."; source scripts/env.sh; mkdir -p evidencias
URL=$(aws sqs get-queue-url --queue-name guias $EP --query QueueUrl --output text)
limpar() { aws sqs purge-queue --queue-url "$URL" $EP; sleep 2; }

echo ">> Experimento 1: um consumidor (≈50 s para ver a inválida voltar 3x)"
limpar
python3 -u consumidor.py > evidencias/02_um_consumidor.txt 2>&1 & C1=$!
sleep 2; python3 produtor.py | tee evidencias/02_produtor.txt
sleep 50; kill $C1
echo "--- reentregas da inválida:"; grep "falhou" evidencias/02_um_consumidor.txt

echo ">> Experimento 2: dois consumidores (≈35 s)"
limpar
python3 -u consumidor.py > evidencias/03_consumidor_A.txt 2>&1 & A=$!
python3 -u consumidor.py > evidencias/03_consumidor_B.txt 2>&1 & B=$!
sleep 3; python3 produtor.py
sleep 35; kill $A $B
{
  for f in evidencias/03_consumidor_A.txt evidencias/03_consumidor_B.txt; do
    echo "== $f: $(grep -c 'guia G-' "$f") guias"
    grep -o 'G-R-[0-9]*' "$f" | tr '\n' ' '; echo
  done
} | tee evidencias/03_resumo_divisao.txt
echo "Pronto. Tire prints dos terminais também."
