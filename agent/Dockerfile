
# Build Stage
FROM python:3.12-slim-trixie AS builder

# Set working directory
WORKDIR /opt/venv

# Install system Dependencies
RUN apt-get update -qq && apt-get upgrade -y \ 
        && apt-get install -y --no-install-recommends \
        build-essential \
        && rm -rf /var/lib/apt/lists/* 

# Set up Virtual Python env
RUN python -m venv .

# Set Executable Environmental variables
ENV PATH="/opt/venv/bin:${PATH}"
ENV PYTHONPATH="/opt/venv/lib/python3.12/site-packages"

# Create the non-root user in the builder stage
RUN groupadd -g 1001 appgroup && \
    useradd -u 1001 -g appgroup -M -s /usr/bin/nologin appuser


# Copy Requirements.txt to Current Working Directory
# NOTE: The trailing slash explicitly tells Docker that 
# the destination is a directory. If your current working 
# directory somehow does not exist yet, Docker will safely
#  create it as a folder and place the file inside it.
COPY requirements.txt ./

# Update pip and Install Python Packages
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt
# ==============================================================================
# STAGE 2: RUNTIME
# Distroless: no shell, no package manager, no apt. ~50MB. Minimal attack surface.
# Only the venv and app code come across — no compilers, no headers, no apt cache.
# ==============================================================================

FROM gcr.io/distroless/python3-debian13 AS runtime

WORKDIR /app

# By default Python saves up log messages and writes them out in batches, so
# `docker logs` shows nothing until then.
# PYTHONUNBUFFERED=1 makes it print each line right away.
ENV PYTHONUNBUFFERED=1

# Prevents Python from creating .pyc files on disk. 
# Creating .pyc files adds unnecessary file writes and disk clutter
ENV PYTHONDONTWRITEBYTECODE=1

#  Bring over user accounts & virtual environment physically
COPY --from=builder /etc/passwd /etc/passwd
COPY --from=builder /etc/group /etc/group
COPY --from=builder /opt/venv /opt/venv

# Configure environment variables pointing to those copied files
ENV PATH="/opt/venv/bin:${PATH}"
ENV PYTHONPATH="/opt/venv/lib/python3.12/site-packages"

# Copy Code from Local to container
COPY --chown=1001:1001  remediation/ ./remediation
COPY --chown=1001:1001  schemas/ ./schemas
COPY --chown=1001:1001  main.py ./

# Drop root by Setting the User:Group. Numeric UID:GID because distroless can't resolve usernames
USER 1001:1001

EXPOSE 8000

# HealthCheck 
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
            CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://localhost:8000/healthz')"]


CMD ["-m", "uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]