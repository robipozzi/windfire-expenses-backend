import logging
import os
import sys

from config.settings import settings

LEVELS = {
    "NOTSET": logging.NOTSET,
    "DEBUG": logging.DEBUG,
    "INFO": logging.INFO,
    "WARNING": logging.WARNING,
    "ERROR": logging.ERROR,
    "CRITICAL": logging.CRITICAL,
}
# No timestamp and no colors: on the Pi stdout goes to the systemd journal, which adds its own timestamp
LOG_FORMAT = "%(levelname)s - %(name)s - %(message)s"


class LoggerFactory:
    """
    Build loggers that write to stdout only. There are no log files: under systemd stdout goes to the journal
    (StandardOutput=journal), which rotates on its own.

    The level comes from LOG_LEVEL, else DEFAULT_LOG_LEVEL, else INFO (name or number).
    """

    def __init__(self):
        level_str = (os.getenv("LOG_LEVEL") or settings.get('DEFAULT_LOG_LEVEL') or "INFO").strip().upper()
        if level_str.isdigit():
            self.level = int(level_str)
        elif level_str in LEVELS:
            self.level = LEVELS[level_str]
        else:
            print(f"Invalid log level '{level_str}', using INFO")
            self.level = logging.INFO
        self.handler = logging.StreamHandler(sys.stdout)
        self.handler.setFormatter(logging.Formatter(LOG_FORMAT))

    def get_logger(self, logger_name):
        """Return a logger writing to stdout at the configured level."""
        logger = logging.getLogger(logger_name)
        logger.handlers = [self.handler]
        logger.propagate = False
        logger.setLevel(self.level)
        return logger


##############################################
##### Initialize Logger Factory instance #####
##############################################
logger_factory = LoggerFactory()
