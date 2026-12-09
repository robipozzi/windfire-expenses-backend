from fastapi.requests import Request  # pyright: ignore[reportMissingImports]
from fastapi.responses import RedirectResponse  # pyright: ignore[reportMissingImports]

from config.settings import settings

# Initialize logger at the top so it's available everywhere
from logger.loggerFactory import logger_factory

logger = logger_factory.get_logger('middlewares')

HEALTH_PATH = "/v1/monitor/health"


# =====> START - HTTPs enforcement middleware configuration <=====
async def https_enforcement_middleware(request: Request, call_next):
    """
    Custom middleware to enforce HTTPS with exceptions for health checks
    """
    # Skip HTTPS check for health endpoint (useful for load balancers)
    if request.url.path == HEALTH_PATH:
        return await call_next(request)

    # HTTPS is checked from the connection scheme only: X-Forwarded-Proto / X-Forwarded-SSL are client-controlled
    # (no trusted proxy in front of the API), so they are ignored
    if settings.get('ENFORCE_HTTPS') and request.url.scheme != "https":
        https_url = str(request.url).replace("http://", "https://", 1)
        logger.warning(f"🔒 Redirecting HTTP to HTTPS: {request.url.path}")
        return RedirectResponse(url=https_url, status_code=307)

    response = await call_next(request)

    # Add security headers to all responses
    response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["X-XSS-Protection"] = "1; mode=block"

    return response
# =====> END - HTTPs enforcement middleware configuration <=====
