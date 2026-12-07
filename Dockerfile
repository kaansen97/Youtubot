# Dockerfile

# --- Stage 1: Build dependencies ---
    FROM python:3.11-slim as builder
    WORKDIR /app
    
    # Install uv, our fast package installer
    RUN pip install uv
    
    # Copy only the dependency definition file and install dependencies
    # This layer is cached and only re-runs if pyproject.toml changes
    COPY pyproject.toml .
    # Install only the dependencies; the app itself is copied in the final stage
    RUN uv pip install --system -r pyproject.toml
    
    # --- Stage 2: Final application image ---
    FROM python:3.11-slim
    WORKDIR /app
    
    # ffmpeg for Whisper audio transcription, curl for the healthcheck
    RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg curl \
        && rm -rf /var/lib/apt/lists/*
    
    # Deno: JavaScript runtime that recent yt-dlp versions need for YouTube
    COPY --from=denoland/deno:bin /deno /usr/local/bin/deno
    
    # Copy the installed dependencies from the builder stage
    COPY --from=builder /usr/local/lib/python3.11/site-packages /usr/local/lib/python3.11/site-packages
    COPY --from=builder /usr/local/bin /usr/local/bin
    
    # Copy the application source code
    COPY ./src ./src
    COPY ./services ./services
    COPY ./config ./config
    COPY app.py .
    
    # Expose the Streamlit port
    EXPOSE 8501
    
    # Set the healthcheck for the Streamlit app
    HEALTHCHECK --interval=30s --timeout=10s --start-period=5s \
      CMD curl --fail http://localhost:8501/_stcore/health
    
    # Command to run the Streamlit application
    CMD ["streamlit", "run", "app.py", "--server.port=8501", "--server.address=0.0.0.0"]