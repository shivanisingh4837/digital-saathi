# Digital Saathi backend.
#   INTENT_BACKEND=embeddings (default): sentence-transformer model is downloaded at BUILD
#   time and baked into the image; the running container never downloads anything.
#   INTENT_BACKEND=keywords: smaller, faster build; rules only.
FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    HF_HOME=/opt/hf-cache

WORKDIR /srv
RUN mkdir -p /opt/hf-cache

ARG INTENT_BACKEND=embeddings
ARG INTENT_MODEL=sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2

# 1) API packages
COPY requirements.txt requirements-ml.txt ./
RUN pip install -r requirements.txt

# 2) Model packages + model (embeddings only). If anything fails the build still
#    succeeds and the app falls back to keyword rules; /api/health shows which mode runs.
COPY scripts/__init__.py scripts/download_model.py ./scripts/
RUN if [ "$INTENT_BACKEND" = "embeddings" ]; then \
        ( pip install torch --index-url https://download.pytorch.org/whl/cpu \
          && pip install -r requirements-ml.txt \
          && INTENT_MODEL="$INTENT_MODEL" python -m scripts.download_model ) \
        || echo "WARNING: intent model not installed; the app will use keyword rules"; \
    else \
        echo "INTENT_BACKEND=keywords: skipping the model"; \
    fi

# 3) App code (last, so code changes rebuild fast)
COPY app ./app

RUN useradd --create-home saathi && chown -R saathi /srv /opt/hf-cache
USER saathi

# Runtime: use only the baked-in model, never the network.
ENV HF_HUB_OFFLINE=1 \
    TRANSFORMERS_OFFLINE=1

# PORT: Cloud Run and most hosts set it; 8000 locally.
# FORWARDED_ALLOW_IPS: set to "*" only behind a trusted proxy (Cloud Run), so the rate limit
# sees each user's real IP from X-Forwarded-For instead of the proxy's.
ENV PORT=8000
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=90s --retries=3 \
  CMD python -c "import os, urllib.request; urllib.request.urlopen('http://localhost:' + os.environ.get('PORT', '8000') + '/api/health', timeout=4)" || exit 1

CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers"]
