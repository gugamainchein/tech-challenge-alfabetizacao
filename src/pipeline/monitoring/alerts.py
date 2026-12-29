from __future__ import annotations

import logging

import requests

log = logging.getLogger(__name__)


def notify_failure(webhook_url: str | None, run_id: str, pipeline: str, error: str) -> None:
    """Envia aviso simples ao webhook configurado, sem substituir o log persistido."""
    if not webhook_url:
        log.warning("ALERT_WEBHOOK_URL não configurado; aviso externo não foi enviado.")
        return

    message = f"Pipeline `{pipeline}` falhou (execução {run_id}): {error}"
    try:
        response = requests.post(
            webhook_url,
            json={"content": message, "text": message},
            timeout=10,
        )
        response.raise_for_status()
    except requests.RequestException as exc:
        log.error("Falha ao enviar notificação da execução %s: %s", run_id, exc)
