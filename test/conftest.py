import os
import sys

import pytest

APP_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app')
sys.path.insert(0, os.path.abspath(APP_DIR))

# Settings that every test starts from: what the Pi gets from the env file, minus TLS (TestClient talks plain HTTP)
BASE_ENV = {
    'APP_NAME': 'Windfire Expenses Backend',
    'ENFORCE_HTTPS': 'false',
    'ALLOWED_HOSTS': 'testserver',
    'CORS_ORIGINS': 'https://raspberry01:8445',
}
# Keys a developer's shell or app/.env could set: cleared so the tests see the defaults
CLEARED_KEYS = ('ENABLE_API_DOCS', 'ANTHROPIC_API_KEY_FILE', 'LOG_LEVEL', 'DATA_DIR')


@pytest.fixture(autouse=True)
def base_env(monkeypatch):
    for key in CLEARED_KEYS:
        monkeypatch.delenv(key, raising=False)
    for key, value in BASE_ENV.items():
        monkeypatch.setenv(key, value)


@pytest.fixture
def client():
    from fastapi.testclient import TestClient

    from expensesApiServer import create_app
    with TestClient(create_app()) as test_client:
        yield test_client
