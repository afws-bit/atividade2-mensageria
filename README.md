# Rota Vital — Mensageria com fila compatível com SQS

Atividade individual 2 (Mensageria) · Infraestrutura de Software · ADS · CESAR School · 2026.2
Aluno(a): Augusto Freitas Wanderley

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
| 1 consumidor: guias geradas | 20 de 20 (G-R-001 a G-R-020) |
| 1 consumidor: reentregas da inválida | horários 23:49:32, 23:49:47, 23:50:02, 23:50:17 (a cada 15 s) · ApproximateReceiveCount 1, 2, 3, 4 |
| 2 consumidores: divisão | PID 6973 → 10 guias (ímpares) · PID 6974 → 10 guias (pares) |
| 2 consumidores: ordem mantida? | Não há ordem única: cada consumidor processou as suas em sequência, mas os dois rodaram em paralelo. A inválida também alternou entre eles (A recebeu na 1ª e 3ª vez, B na 2ª). |


## Perguntas

### 1. Por que o consumidor só apaga a mensagem depois de processar? O que aconteceria se apagasse antes?

Apagar a mensagem é a forma de o consumidor confirmar para a fila que terminou o trabalho. Se ele apaga só depois de processar, qualquer falha no meio do caminho (erro no código, processo derrubado, máquina desligada) faz a mensagem continuar na fila, e ela volta a ser entregue depois do visibility timeout. Assim nenhum pedido se perde.

Se apagasse antes de processar e o processamento falhasse, a mensagem já teria saído da fila e o pedido sumiria sem ninguém perceber. No Rota Vital, isso seria uma requisição de bolsa de sangue sem guia de transporte emitida.

### 2. Com dois consumidores, como as mensagens se dividiram? A ordem foi mantida? O que a documentação do SQS diz sobre ordem nas filas padrão?

As 20 mensagens válidas se dividiram igualmente: o consumidor A processou 10 (R-001, R-003, ..., R-019, as ímpares) e o consumidor B processou as outras 10 (R-002, R-004, ..., R-020, as pares). Nenhuma guia foi gerada duas vezes, porque enquanto uma mensagem está com um consumidor ela fica invisível para o outro.

A ordem não foi mantida de forma global: cada consumidor viu as suas em sequência, mas como os dois processam ao mesmo tempo, não existe mais uma ordem única. A documentação do SQS diz que a fila padrão faz "best-effort ordering", ou seja, tenta entregar na ordem de envio, mas não garante. Quando a ordem importa, é preciso usar uma fila FIFO.

### 3. A fila padrão garante entrega pelo menos uma vez, e a mesma mensagem pode chegar duas vezes. O que isso exige do consumidor? Como vocês o tornariam idempotente?

Exige que o consumidor seja idempotente: processar a mesma mensagem duas vezes tem que dar o mesmo resultado que processar uma vez só. Sem isso, um pedido duplicado poderia gerar duas guias de transporte para a mesma requisição.

Eu usaria o requisicaoId como chave única. Antes de emitir a guia, o consumidor verifica se já existe uma guia para aquele requisicaoId (por exemplo, numa tabela de banco com chave única ou com um insert condicional). Se já existir, ele não emite de novo, só apaga a mensagem da fila. Se não existir, emite a guia e registra o id.

### 4. Expliquem o visibility timeout com o que viram na mensagem inválida. Para que serve uma DLQ?

Quando um consumidor recebe uma mensagem, ela não sai da fila, só fica invisível para os outros consumidores durante o visibility timeout, que na minha fila era de 15 segundos. Se o consumidor não apagar a mensagem nesse tempo, a fila entende que ele falhou e a torna visível de novo.

Foi exatamente o que aconteceu com a mensagem inválida: o consumidor dava erro por falta do requisicaoId e não apagava. Ela voltou às 23:49:32, 23:49:47, 23:50:02 e 23:50:17, sempre com 15 segundos de diferença, e o ApproximateReceiveCount subiu de 1 para 4.

O problema é que uma mensagem com erro permanente voltaria para sempre, gastando processamento. A DLQ (dead-letter queue, fila de mensagens mortas) resolve isso: depois de um número máximo de tentativas (maxReceiveCount, por exemplo 3), a mensagem é movida para essa fila separada, onde pode ser analisada depois sem atrapalhar a fila principal.

### 5. No Rota Vital, qual a diferença entre o hospital chamar a emissão de guia diretamente (síncrono) e passar por uma fila (assíncrono)? O que se ganha e o que se perde?

No modelo síncrono, o hospital chama o serviço de emissão e fica esperando a resposta, recebendo a guia na hora. Mas ele fica dependente desse serviço: se o emissor estiver lento, fora do ar ou sobrecarregado, o pedido do hospital falha ou demora.

Com a fila, o hospital só publica o pedido e segue em frente; o emissor processa quando puder. Ganha-se:
- o pedido não se perde se o emissor cair, porque fica guardado na fila;
- picos de demanda são absorvidos pela fila em vez de derrubar o serviço;
- dá para escalar colocando mais consumidores, como vimos com dois;
- o hospital e o emissor ficam desacoplados.

Perde-se:
- a resposta deixa de ser imediata, então o hospital precisa de outra forma de saber que a guia saiu (notificação ou consulta de status);
- é preciso tratar mensagens duplicadas (idempotência) e a falta de ordem garantida;
- tem uma peça a mais para operar e monitorar (a fila e a DLQ).

Em um caso urgente, em que o hospital precisa da confirmação na hora, o síncrono pode fazer mais sentido; para emissão de guias em volume, a fila é mais robusta.

## Evidências

Ver [`evidencias/`](evidencias/): ElasticMQ no ar e fila criada, produtor, um consumidor com a inválida voltando, dois consumidores dividindo o trabalho (e DLQ, se feito).

## Uso de IA

Declaração conforme PO-CESAR-021.

- **Ferramenta:** Claude (Anthropic).
- **Finalidade:** montar os scripts de apoio (criação da fila, coleta de evidências, DLQ) e o esqueleto deste README. O produtor e o consumidor seguem o código do enunciado.
- **Como validei:** rodei tudo no meu computador, conferi os logs e prints em `evidencias/` e escrevi as respostas com minhas palavras.
