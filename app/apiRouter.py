from fastapi import APIRouter  # pyright: ignore[reportMissingImports]

# Initialize logger at the top so it's available everywhere
from logger.loggerFactory import logger_factory
from routers.healthRouters import router as healthRouters

logger = logger_factory.get_logger('apiRouter')

api = APIRouter(prefix="/v1")

# include routes to a root route
logger.debug("Including routers...")
api.include_router(healthRouters)
