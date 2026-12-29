"""Limites de custo do batch, da Silver e da qualidade."""


def job_byte_cap(per_job_limit: int, remaining_run_limit: int) -> int:
    """Teto de bytes do próximo job."""
    if per_job_limit <= 0:
        raise ValueError("Limite de bytes por job precisa ser maior que zero.")
    if remaining_run_limit <= 0:
        raise RuntimeError("Orçamento agregado da execução esgotado; job não iniciado.")
    return min(per_job_limit, remaining_run_limit)
