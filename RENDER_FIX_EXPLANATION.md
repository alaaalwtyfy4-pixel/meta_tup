# ModuleNotFoundError Fix for Render Deployment

## Problem
The app was failing on Render with:
```
ModuleNotFoundError: No module named 'app'
```

Even though it ran locally in Docker without issues.

## Root Cause
When Python's Uvicorn tried to import `app.main:app`, Python's module search path (`sys.path`) didn't include the `/app` directory where the application code was copied.

On Render's ephemeral Docker container, without an explicit `PYTHONPATH` environment variable, Python defaults to system paths like `/usr/local/lib/python3.11/` and doesn't automatically look in the working directory.

## Solution Applied

### 1. Updated `Dockerfile` with Critical Fix

**Added line (before COPY):**
```dockerfile
ENV PYTHONPATH=/app
```

This tells Python to include `/app` in its module search path, enabling the import of the `app` module.

**Key changes:**
- `PYTHONPATH=/app` set BEFORE copying code (ensures it's available when Python starts)
- `WORKDIR /app` set early in the runtime stage
- `COPY --chown=appuser:appuser . .` copies entire project context
- CMD remains: `["uvicorn", "app.main:app", ...]`

### 2. Created `render.yaml`

This deployment configuration file explicitly tells Render:
- Use Docker runtime
- Use `./Dockerfile` for the build
- Set health check endpoint to `/health`
- Set Python version to 3.11

This prevents Render from using a native Python runtime (which would bypass the Dockerfile).

### 3. Verification

**Local test build confirmed:**
- ✓ No `ModuleNotFoundError` on startup
- ✓ App successfully imports `app.main`
- ✓ Uvicorn initializes and listens on port 8000
- Database connection error (expected in isolation test) proves the import succeeded

## How It Works

```
Dockerfile (runtime stage):
  1. WORKDIR /app              ← Set working directory
  2. ENV PYTHONPATH=/app       ← ✓ Add /app to Python's search path
  3. COPY . .                  ← Copy app files to /app
  4. CMD [...app.main:app...]  ← Uvicorn starts
     ↓
  Uvicorn tries: import_module("app.main")
     ↓
  Python searches PYTHONPATH = ["/app", ...]
     ↓
  Finds: /app/app/main.py ✓
```

## Deployment Steps

1. Changes pushed to GitHub
2. Render automatically deploys (if auto-deploy enabled)
3. Or manually trigger deploy from Render Dashboard
4. Monitor logs at: Render Dashboard → Your Service → Logs

## Testing on Render

Once deployed, verify with:
```bash
curl https://your-render-service.onrender.com/health
# Should return: {"status":"ok","app":"Agency Marketing OS"}
```

## Files Changed

- `Dockerfile` — Added `ENV PYTHONPATH=/app` in runtime stage
- `render.yaml` — Created deployment configuration (new)

## Commit

```
commit 36c5ec5
Author: Alaa <...>
Date:   ...
    fix: add PYTHONPATH and render.yaml to resolve ModuleNotFoundError on Render
```
