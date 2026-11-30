#!/usr/bin/env bash
# Passo 2: cria a fila "guias" com visibility timeout de 15 s e mostra os atributos.
# Antes, em outro terminal:  docker run --rm -p 9324:9324 softwaremill/elasticmq-native
set -eu
cd "$(dirname "$0")/.."; source scripts/env.sh; mkdir -p evidencias
{
  echo "== create-queue"
  aws sqs create-queue --queue-name guias --attributes VisibilityTimeout=15 $EP
  echo "== list-queues"; aws sqs list-queues $EP
  echo "== atributos"
  aws sqs get-queue-attributes --queue-url "$(aws sqs get-queue-url --queue-name guias $EP --query QueueUrl --output text)" \
    --attribute-names All $EP
} 2>&1 | tee evidencias/01_fila_criada.txt
