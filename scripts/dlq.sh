#!/usr/bin/env bash
# OPCIONAL: fila de mensagens mortas. Depois de 3 recebimentos sem delete,
# a mensagem inválida sai de "guias" e vai para "guias-dlq".
set -eu
cd "$(dirname "$0")/.."; source scripts/env.sh; mkdir -p evidencias
URL=$(aws sqs get-queue-url --queue-name guias $EP --query QueueUrl --output text)
DLQ_URL=$(aws sqs create-queue --queue-name guias-dlq $EP --query QueueUrl --output text)
DLQ_ARN=$(aws sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn \
  $EP --query Attributes.QueueArn --output text)
cat > /tmp/redrive.json <<JSON
{"RedrivePolicy": "{\"deadLetterTargetArn\":\"$DLQ_ARN\",\"maxReceiveCount\":\"3\"}"}
JSON
aws sqs set-queue-attributes --queue-url "$URL" --attributes file:///tmp/redrive.json $EP
aws sqs purge-queue --queue-url "$URL" $EP; sleep 2
{
  echo "== RedrivePolicy"; aws sqs get-queue-attributes --queue-url "$URL" --attribute-names RedrivePolicy $EP
  python3 -u consumidor.py & C=$!
  sleep 2; python3 produtor.py
  sleep 60; kill $C
  echo "== mensagens na DLQ"
  aws sqs receive-message --queue-url "$DLQ_URL" --attribute-names All $EP
} 2>&1 | tee evidencias/04_dlq.txt
