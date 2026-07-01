# =============================================================================
# Agency Marketing OS — FastAPI Backend
# Multi-stage production image (Python 3.11)
# Production-ready for Render deployment
# =============================================================================

# ---- Stage 1: Builder ----
FROM python:3.11-slim AS builder

WORKDIR /build

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

# Create virtual environment
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip setuptools wheel && \
    pip install --no-cache-dir -r requirements.txt

# ---- Stage 2: Runtime ----
FROM python:3.11-slim AS runtime

# Install runtime dependencies only
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user
RUN groupadd -r appuser && useradd -r -g appuser -d /app -s /sbin/nologin appuser

# Set working directory FIRST
WORKDIR /app

# Copy virtual environment from builder
COPY --from=builder /opt/venv /opt/venv

# Set PATH to use venv python
ENV PATH="/opt/venv/bin:$PATH"

# CRITICAL FIX: Set PYTHONPATH before copying code
# This ensures Python can find the 'app' module when Uvicorn starts
ENV PYTHONPATH=/app

# Copy entire project context with correct ownership
COPY --chown=appuser:appuser . .

# Create logs directory with correct permissions
RUN mkdir -p /app/logs && chown -R appuser:appuser /app

# Don't run as root
USER appuser

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD curl -f http://localhost:8000/health || exit 1

EXPOSE 8000

# Production server configuration
# Using --workers 4 for multi-core processing
# --proxy-headers allows Nginx/Render to forward headers
# --forwarded-allow-ips "*" trusts all forwarded IPs (safe on Render)
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "4", "--proxy-headers", "--forwarded-allow-ips", "*"]
