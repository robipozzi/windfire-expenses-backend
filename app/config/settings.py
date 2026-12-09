import os
from typing import Any

from dotenv import load_dotenv  # pyright: ignore[reportMissingImports]

BOOLEAN_KEYS = ('ENFORCE_HTTPS', 'ENABLE_API_DOCS')
INTEGER_KEYS = ('API_PORT', 'API_PORT_SECURE', 'KEYCLOAK_SERVER_PORT')
DEFAULTS = {
    'APP_NAME': 'Windfire Expenses Backend',
    'API_HOST': '0.0.0.0',
    'API_PORT': '8000',
    'API_PORT_SECURE': '8446',
    'DATA_DIR': './data',
}


class Settings:
    """Read configuration from the environment, after loading the .env file of the working directory"""

    def __init__(self):
        # Only ./.env (the app directory, WorkingDirectory of the systemd unit): no search in parent folders.
        # Values already in the environment (systemd unit, shell) win over the file.
        load_dotenv(dotenv_path=os.path.join(os.getcwd(), '.env'))

    def get(self, key: str) -> Any:
        """
        Get a configuration value by key.

        Boolean flags: true/1/yes/on (any case) enable them, anything else or unset disables them.
        Integer values: None when unset or not a number.
        Anything else: the string value, the default in DEFAULTS, or None.
        """
        raw = os.getenv(key)
        if key in BOOLEAN_KEYS:
            return isinstance(raw, str) and raw.strip().lower() in ('true', '1', 'yes', 'on')

        if raw is None or raw.strip() == '':
            raw = DEFAULTS.get(key)

        if key in INTEGER_KEYS:
            if raw is None:
                return None
            try:
                return int(raw.strip())
            except (ValueError, TypeError):
                print(f"Invalid integer for {key}: {raw}")
                return None

        return raw

    def anthropic_api_key(self) -> str:
        """
        Return the Anthropic API key, read from the file named by ANTHROPIC_API_KEY_FILE.

        On the Pi that file is the systemd credential windfire-expenses-backend-anthropic, decrypted by systemd
        into the unit's read-only credentials directory. The key itself is never taken from an environment variable.
        """
        path = os.getenv('ANTHROPIC_API_KEY_FILE')
        if not path:
            raise RuntimeError("ANTHROPIC_API_KEY_FILE is not set")
        try:
            with open(path, encoding='utf-8') as key_file:
                key = key_file.read().strip()
        except OSError as e:
            raise RuntimeError(f"Cannot read ANTHROPIC_API_KEY_FILE ({path}): {e.strerror}") from None
        if not key:
            raise RuntimeError(f"ANTHROPIC_API_KEY_FILE ({path}) is empty")
        return key


####################################################
##### Initialize configuration reader instance #####
####################################################
settings = Settings()
