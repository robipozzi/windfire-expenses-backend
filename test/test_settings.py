import pytest


def test_defaults():
    from config.settings import settings
    assert settings.get('ENABLE_API_DOCS') is False
    assert settings.get('API_PORT_SECURE') == 8446
    assert settings.get('DATA_DIR') == './data'


def test_anthropic_api_key_from_file(monkeypatch, tmp_path):
    from config.settings import settings
    key_file = tmp_path / 'windfire-expenses-backend-anthropic'
    key_file.write_text('sk-ant-test-key\n')
    monkeypatch.setenv('ANTHROPIC_API_KEY_FILE', str(key_file))
    assert settings.anthropic_api_key() == 'sk-ant-test-key'


def test_anthropic_api_key_file_not_set():
    from config.settings import settings
    with pytest.raises(RuntimeError, match='ANTHROPIC_API_KEY_FILE is not set'):
        settings.anthropic_api_key()


def test_anthropic_api_key_file_missing(monkeypatch, tmp_path):
    from config.settings import settings
    monkeypatch.setenv('ANTHROPIC_API_KEY_FILE', str(tmp_path / 'missing'))
    with pytest.raises(RuntimeError, match='Cannot read'):
        settings.anthropic_api_key()


def test_anthropic_api_key_file_empty(monkeypatch, tmp_path):
    from config.settings import settings
    key_file = tmp_path / 'empty'
    key_file.write_text('\n')
    monkeypatch.setenv('ANTHROPIC_API_KEY_FILE', str(key_file))
    with pytest.raises(RuntimeError, match='is empty'):
        settings.anthropic_api_key()


def test_anthropic_api_key_not_read_from_env(monkeypatch):
    from config.settings import settings
    monkeypatch.setenv('ANTHROPIC_API_KEY', 'sk-ant-from-env')
    with pytest.raises(RuntimeError):
        settings.anthropic_api_key()
