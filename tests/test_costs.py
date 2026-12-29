import pytest

from pipeline.costs import job_byte_cap


def test_job_byte_cap_uses_the_smallest_limit():
    assert job_byte_cap(1_000, 600) == 600
    assert job_byte_cap(600, 1_000) == 600


def test_job_byte_cap_rejects_non_positive_limits():
    with pytest.raises(ValueError):
        job_byte_cap(0, 100)
    with pytest.raises(RuntimeError):
        job_byte_cap(100, 0)
