import pytest

UI_ORIGIN = 'https://raspberry01:8445'


def test_health(client):
    response = client.get('/v1/monitor/health')
    assert response.status_code == 200
    assert response.json() == {'status': 'healthy', 'service': 'Windfire Expenses Backend'}


@pytest.mark.parametrize('path', ['/docs', '/redoc', '/openapi.json', '/'])
def test_api_docs_disabled_by_default(client, path):
    assert client.get(path).status_code == 404


def test_api_docs_enabled(monkeypatch):
    from fastapi.testclient import TestClient

    from expensesApiServer import create_app
    monkeypatch.setenv('ENABLE_API_DOCS', 'true')
    with TestClient(create_app()) as client:
        assert client.get('/openapi.json').status_code == 200


def test_cors_allows_ui_origin(client):
    response = client.options('/v1/monitor/health', headers={
        'Origin': UI_ORIGIN,
        'Access-Control-Request-Method': 'GET',
    })
    assert response.status_code == 200
    assert response.headers['access-control-allow-origin'] == UI_ORIGIN


@pytest.mark.parametrize('origin', ['https://evil.example', 'http://raspberry01:8445', 'https://raspberry01:8443'])
def test_cors_rejects_other_origins(client, origin):
    response = client.options('/v1/monitor/health', headers={
        'Origin': origin,
        'Access-Control-Request-Method': 'GET',
    })
    assert response.status_code == 400
    assert 'access-control-allow-origin' not in response.headers


def test_cors_wildcard_refused(monkeypatch):
    from expensesApiServer import create_app
    monkeypatch.setenv('CORS_ORIGINS', '*')
    with pytest.raises(ValueError, match='CORS_ORIGINS'):
        create_app()


def test_untrusted_host_rejected(client):
    response = client.get('/v1/monitor/health', headers={'Host': 'attacker.example'})
    assert response.status_code == 400
