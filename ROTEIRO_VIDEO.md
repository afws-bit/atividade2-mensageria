# Roteiro do vídeo (até 3 min) — não precisa ir para o repositório

0:00–0:15  Apresentação: nome, Caminho A (ElasticMQ), objetivo.
0:15–0:40  Fila no ar: terminal com o docker run rodando + create-queue com VisibilityTimeout=15 (ou get-queue-attributes).
0:40–1:00  Código: no consumidor, mostrar que delete_message só roda depois de processar; no produtor, a mensagem inválida.
1:00–1:50  Um consumidor + produtor: 20 guias; esperar a inválida voltar 2–3 vezes (ApproximateReceiveCount subindo, ~15 s entre elas).
1:50–2:40  Ctrl+C, purge, dois consumidores lado a lado (PIDs diferentes) + produtor: mostrar a divisão e a ordem embaralhada.
2:40–3:00  Fechar: confirmação, divisão de trabalho, pelo menos uma vez, reentrega (e DLQ, se fez).

Dica: deixe os terminais lado a lado (tmux ou Windows Terminal dividido) para caber tudo em 3 min.
