import json, os, time, boto3

sqs = boto3.client(
    "sqs", endpoint_url="http://localhost:9324", region_name="us-east-1",
    aws_access_key_id="x", aws_secret_access_key="x")
url = sqs.get_queue_url(QueueName="guias")["QueueUrl"]

def agora():
    return time.strftime("%H:%M:%S")

def processar(pedido):
    if "requisicaoId" not in pedido:
        raise ValueError("mensagem sem requisicaoId")
    print(agora(), os.getpid(), "guia G-" + pedido["requisicaoId"], pedido.get("hospital"), flush=True)

print(agora(), "consumidor PID", os.getpid(), "aguardando mensagens...", flush=True)
while True:
    resp = sqs.receive_message(
        QueueUrl=url, MaxNumberOfMessages=10, WaitTimeSeconds=10,
        MessageSystemAttributeNames=["ApproximateReceiveCount"])
    for m in resp.get("Messages", []):
        try:
            processar(json.loads(m["Body"]))
            # só confirma (apaga) depois de processar com sucesso
            sqs.delete_message(QueueUrl=url, ReceiptHandle=m["ReceiptHandle"])
        except Exception as e:
            # não apaga: a mensagem volta para a fila depois do visibility timeout
            print(agora(), os.getpid(), "falhou; volta para a fila:", e, m.get("Attributes"), flush=True)
