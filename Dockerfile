# ─────────────────────────────────────────────
# Stage 1: Builder — install Python deps
# ─────────────────────────────────────────────
FROM python:3.11-slim AS builder

WORKDIR /app

# Install dependencies into /app/deps (not system-wide)
COPY requirements.txt .
RUN pip install --no-cache-dir --target /app/deps -r requirements.txt

# ─────────────────────────────────────────────
# Stage 2: Final image — lean and non-root
# ─────────────────────────────────────────────
FROM python:3.11-slim

WORKDIR /app

# Copy installed deps from builder stage
COPY --from=builder /app/deps /app/deps
ENV PYTHONPATH=/app/deps

# Copy application code
COPY app/ ./app/

# Security: run as non-root user
RUN useradd --uid 1001 --no-create-home appuser
USER appuser

EXPOSE 8000

# Health check
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"

CMD ["python", "-m", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
