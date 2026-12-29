FROM docker.io/python:3.12.13-alpine3.24 AS builder

WORKDIR /app

# hadolint ignore=DL3018
RUN apk add --no-cache gcc musl-dev postgresql-dev python3-dev

COPY requirements.txt .
RUN python -m venv /venv \
 && /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM docker.io/python:3.12.13-alpine3.24

WORKDIR /app

# hadolint ignore=DL3018
RUN apk add --no-cache postgresql-libs \
 && addgroup -g 10000 -S ngo-service \
 && adduser -u 10000 -S ngo-service -G ngo-service

COPY --from=builder /venv /venv
ENV PATH="/venv/bin:$PATH"

COPY --chown=ngo-service:ngo-service app.py gunicorn.conf.py ./

USER 10000:10000

EXPOSE 8081

CMD ["sh", "-c", "gunicorn --bind 0.0.0.0:${PORT:-8081} app:app"]
