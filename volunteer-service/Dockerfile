FROM docker.io/python:3.12.13-alpine3.24 AS builder

WORKDIR /app

COPY requirements.txt .
RUN python -m venv /venv \
 && /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM docker.io/python:3.12.13-alpine3.24

WORKDIR /app

RUN addgroup -g 10000 -S volunteer-service \
 && adduser -u 10000 -S volunteer-service -G volunteer-service

COPY --from=builder /venv /venv
ENV PATH="/venv/bin:$PATH"

COPY --chown=volunteer-service:volunteer-service app.py gunicorn.conf.py ./

USER 10000:10000

EXPOSE 8083

CMD ["sh", "-c", "gunicorn --bind 0.0.0.0:${PORT:-8083} app:app"]
