FROM docker.io/golang:1.26.5-alpine3.24 AS builder

WORKDIR /app

COPY . .

RUN go mod tidy \
 && CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /app/donation .

FROM docker.io/alpine:3.24

WORKDIR /app

# hadolint ignore=DL3018
RUN apk add --no-cache ca-certificates \
 && addgroup -g 10000 -S donation-service \
 && adduser -u 10000 -S donation-service -G donation-service

COPY --from=builder --chown=donation-service:donation-service /app/donation ./donation

USER 10000:10000

EXPOSE 8082

CMD ["./donation"]
