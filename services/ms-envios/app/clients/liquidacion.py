from app.internal import call

def notificar_entrega_liquidacion(base_url, payload):
    return call("POST", base_url.rstrip("/") + "/internal/desde-entrega", json=payload)
