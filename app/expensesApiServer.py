import os
import sys
from contextlib import asynccontextmanager
from datetime import UTC, datetime

import uvicorn  # pyright: ignore[reportMissingImports]
from fastapi import FastAPI, HTTPException  # pyright: ignore[reportMissingImports]
from fastapi.middleware.cors import CORSMiddleware  # pyright: ignore[reportMissingImports]
from fastapi.middleware.gzip import GZipMiddleware  # pyright: ignore[reportMissingImports]
from fastapi.requests import Request  # pyright: ignore[reportMissingImports]
from fastapi.responses import JSONResponse, RedirectResponse  # pyright: ignore[reportMissingImports]
from starlette.middleware.trustedhost import TrustedHostMiddleware  # pyright: ignore[reportMissingImports]

from apiRouter import api
from config.settings import settings

# Initialize logger at the top so it's available everywhere
from logger.loggerFactory import logger_factory
from middlewares import https_enforcement_middleware

logger = logger_factory.get_logger('expensesApiServer')


def split_list(value):
    """Split a comma-separated setting into a list of non-empty, trimmed items"""
    return [item.strip() for item in (value or '').split(',') if item.strip()]


@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Lifespan event handler to initialize Windfire Expenses Backend on startup
    """
    logger.info("Windfire Expenses Backend initialized")
    yield


# ************************************************************
# *************** START Initialize FastAPI app ***************
# ************************************************************
def create_app() -> FastAPI:
    """
    Build the FastAPI application from the current settings.
    Raises ValueError when the configuration is not acceptable (CORS_ORIGINS containing '*').
    """
    enable_api_docs = settings.get('ENABLE_API_DOCS')
    # CORS origins are full origins (scheme://host[:port]) of browser apps calling the API, not hostnames
    cors_origins = split_list(settings.get('CORS_ORIGINS'))
    allowed_hosts = split_list(settings.get('ALLOWED_HOSTS'))

    if '*' in cors_origins:
        raise ValueError("CORS_ORIGINS must not contain '*': list the allowed browser origins explicitly "
                         "(scheme://host[:port], comma-separated) or leave it empty to disable cross-origin requests")

    app = FastAPI(
        title=settings.get('APP_NAME'),
        summary="Windfire Expenses REST API",
        version="0.1.0",
        lifespan=lifespan,
        redirect_slashes=False,
        # Swagger UI, ReDoc and the OpenAPI document are served only when enabled (default: disabled)
        docs_url="/docs" if enable_api_docs else None,
        redoc_url="/redoc" if enable_api_docs else None,
        openapi_url="/openapi.json" if enable_api_docs else None,
    )
    if enable_api_docs:
        logger.info("📖 API docs enabled at /docs, /redoc and /openapi.json")
    else:
        logger.info("API docs disabled (set ENABLE_API_DOCS=true to enable them)")

    # ================== CORS ==================
    logger.info(f"CORS origins configured: {cors_origins or 'none (cross-origin requests disabled)'}")
    # The API authenticates with bearer tokens in the Authorization header, not cookies, so no credentialed CORS
    app.add_middleware(
        CORSMiddleware,
        allow_origins=cors_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type"],
    )

    # ================== TLS / trusted hosts ==================
    if settings.get('ENFORCE_HTTPS'):
        logger.info("🔒 HTTPS enforcement enabled - all HTTP requests will be redirected to HTTPS")
    else:
        logger.warning("⚠️  HTTPS enforcement disabled - API accessible via HTTP (not recommended for production)")

    if allowed_hosts and allowed_hosts != ['*']:
        logger.info(f"🛡️  Trusted hosts configured: {allowed_hosts}")
        app.add_middleware(TrustedHostMiddleware, allowed_hosts=allowed_hosts)

    @app.middleware("http")
    async def custom_https_middleware(request: Request, call_next):
        return await https_enforcement_middleware(request, call_next)

    app.add_middleware(GZipMiddleware, minimum_size=100)

    # Include API router to enable API endpoints
    app.include_router(api)

    # Root endpoint redirecting to API docs, only registered when the docs are enabled (404 otherwise)
    if enable_api_docs:
        @app.get("/", tags=["Root"])
        async def root():
            return RedirectResponse("/docs")

    @app.exception_handler(HTTPException)
    async def http_exception_handler(request: Request, exc: HTTPException):
        return JSONResponse(
            status_code=exc.status_code,
            content={
                "detail": exc.detail,
                "path": request.url.path,
                "timestamp": datetime.now(UTC).isoformat(),
            },
        )

    @app.exception_handler(Exception)
    async def global_exception_handler(request: Request, exc: Exception):
        logger.error(f"Unexpected error: {exc}")
        return JSONResponse(
            status_code=500,
            content={
                "detail": "An unexpected error occurred",
                "path": request.url.path,
            },
        )

    return app
# **********************************************************
# *************** END Initialize FastAPI app ***************
# **********************************************************


#################################
##### Main program function #####
#################################
def main():
    try:
        app = create_app()
    except ValueError as e:
        logger.error(str(e))
        sys.exit(1)

    logger.info("Configuration loaded successfully.")
    for key in ('APP_NAME', 'API_HOST', 'API_PORT', 'API_PORT_SECURE', 'SSL_KEYFILE', 'SSL_CERTFILE', 'ENFORCE_HTTPS',
                'ALLOWED_HOSTS', 'ENABLE_API_DOCS', 'DATA_DIR', 'KEYCLOAK_SERVER', 'KEYCLOAK_SERVER_PORT',
                'KEYCLOAK_ISSUER_URL', 'KEYCLOAK_CA_PATH'):
        logger.info(f"  {key}: {settings.get(key)}")
    logger.info(f"  ENVIRONMENT: {os.getenv('ENVIRONMENT')}")
    logger.info(f"  ANTHROPIC_API_KEY_FILE set: {bool(os.getenv('ANTHROPIC_API_KEY_FILE'))}")

    host = settings.get('API_HOST')
    ssl_keyfile = settings.get('SSL_KEYFILE')
    ssl_certfile = settings.get('SSL_CERTFILE')
    use_ssl = ssl_keyfile and ssl_certfile

    if settings.get('ENFORCE_HTTPS') and use_ssl:
        for path in (ssl_keyfile, ssl_certfile):
            if not os.path.exists(path):
                logger.error(f"SSL file not found: {path}")
                sys.exit(1)
        port = settings.get('API_PORT_SECURE')
        logger.info(f"🔒 Starting server with HTTPS on {host}:{port}")
        # proxy_headers=False so X-Forwarded-* headers never change the scheme or client address
        uvicorn.run(app, host=host, port=port, ssl_keyfile=ssl_keyfile, ssl_certfile=ssl_certfile,
                    proxy_headers=False)
    else:
        if settings.get('ENFORCE_HTTPS'):
            logger.warning("⚠️  ENFORCE_HTTPS is enabled but SSL_KEYFILE / SSL_CERTFILE are not set")
        port = settings.get('API_PORT')
        logger.info(f"🌐 Starting server with HTTP on {host}:{port}")
        logger.warning("⚠️  Running without TLS/SSL - not recommended for production")
        uvicorn.run(app, host=host, port=port, proxy_headers=False)


################### MAIN PROGRAM EXECUTION ###################
if __name__ == "__main__":
    main()
