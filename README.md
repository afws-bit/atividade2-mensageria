# Rota Vital — Mensageria com fila compatível com SQS

Atividade individual 2 (Mensageria) · Infraestrutura de Software · ADS · CESAR School · 2026.2
Aluno(a): Augusto Freitas · Vídeo: [LINK DO VÍDEO]

Um **produtor** publica 20 requisições do Rota Vital e 1 inválida na fila `guias`. **Consumidores** retiram, geram a guia de transporte e só então confirmam (apagam) a mensagem.

**Caminho escolhido: A — ElasticMQ local** (Docker, mesma API do Amazon SQS, sem conta AWS).

## Estrutura

```
produtor.py              # publica R-001..R-020 + 1 mensagem sem requisicaoId
consumidor.py            # recebe, processa, apaga só se der certo (mostra o PID)
scripts/env.sh           # credenciais falsas + endpoint do ElasticMQ
scripts/criar_fila.sh    # Passo 2: cria a fila guias (VisibilityTimeout=15)
scripts/evidencias.sh    # Passo 5: 1 consumidor, depois 2, grava logs em evidencias/
scripts/dlq.sh           # opcional: DLQ com maxReceiveCount=3
evidencias/              # prints e logs
```

## Como rodar

Pré-requisitos: Docker, AWS CLI v2, Python 3.12. No Windows, use WSL ou Git Bash.

```bash
pip install -r requirements.txt     # boto3

# Terminal 1 — fila no ar
docker run --rm -p 9324:9324 softwaremill/elasticmq-native

# Terminal 2 — criar a fila
export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1
aws sqs create-queue --queue-name guias --attributes VisibilityTimeout=15 \
  --endpoint-url http://localhost:9324

# Experimento 1 — um consumidor
python3 consumidor.py          # terminal 2
python3 produtor.py            # terminal 3
# observar: 20 guias + a inválida voltando a cada ~15 s com ApproximateReceiveCount 1, 2, 3...

# Experimento 2 — dois consumidores (Ctrl+C em tudo antes)
aws sqs purge-queue --queue-url http://localhost:9324/000000000000/guias --endpoint-url http://localhost:9324
python3 consumidor.py          # terminal 2
python3 consumidor.py          # terminal 3
python3 produtor.py            # terminal 4
```

Atalho: `bash scripts/criar_fila.sh` e depois `bash scripts/evidencias.sh` (com o ElasticMQ rodando).
Opcional: `bash scripts/dlq.sh` configura a DLQ e mostra a inválida indo para `guias-dlq` depois de 3 tentativas.

## Resultados observados

| Experimento | Resultado |
|---|---|
| 1 consumidor: guias geradas | __ de 20 |
| 1 consumidor: reentregas da inválida | horários __, __, __ · ApproximateReceiveCount __, __, __ |
| 2 consumidores: divisão | PID ____ → __ guias · PID ____ → __ guias |
| 2 consumidores: ordem mantida? | ______ |
| DLQ (opcional) | inválida foi para `guias-dlq` após __ recebimentos |

## Perguntas

### 1. Por que o consumidor só apaga a mensagem depois de processar? O que aconteceria se apagasse antes?

_Responder com suas palavras._

### 2. Com dois consumidores, como as mensagens se dividiram? A ordem foi mantida? O que a documentação do SQS diz sobre ordem nas filas padrão?

_Responder com suas palavras, usando os números da tabela acima._

### 3. A fila padrão garante entrega pelo menos uma vez, e a mesma mensagem pode chegar duas vezes. O que isso exige do consumidor? Como vocês o tornariam idempotente?

_Responder com suas palavras._

### 4. Expliquem o visibility timeout com o que viram na mensagem inválida. Para que serve uma DLQ?

_Responder com suas palavras._

### 5. No Rota Vital, qual a diferença entre o hospital chamar a emissão de guia diretamente (síncrono) e passar por uma fila (assíncrono)? O que se ganha e o que se perde?

_Responder com suas palavras._

## Evidências

Ver [`evidencias/`](evidencias/): ElasticMQ no ar e fila criada, produtor, um consumidor com a inválida voltando, dois consumidores dividindo o trabalho (e DLQ, se feito).

## Uso de IA

Declaração conforme PO-CESAR-021.

- **Ferramenta:** Claude (Anthropic).
- **Finalidade:** montar os scripts de apoio (criação da fila, coleta de evidências, DLQ) e o esqueleto deste README. O produtor e o consumidor seguem o código do enunciado.
- **Como validei:** rodei tudo no meu computador, conferi os logs e prints em `evidencias/` e escrevi as respostas com minhas palavras. _(ajuste conforme o que você realmente fez)_
