# FARAZ Realtime (NestJS)

JWT-authenticated WebSocket gateway for notifications and event fan-out.

## Run

```bash
npm install
cp .env.example .env   # match JWT_SECRET + REALTIME_INTERNAL_KEY with the API
npm run start:dev
```

- Health: http://localhost:8080/health
- Socket: `ws://localhost:8080/ws?token=<access_token>`

## Protocol

Server sends `connected`, `notification`, `pong`; clients may send `ping`.
Invalid/missing tokens close with code `4001`.

API → gateway: `POST /internal/notify` with `X-Internal-Key`. When `REDIS_URL` is
configured, the API publishes to `hamafza:events` and every gateway instance
subscribes, enabling horizontal scaling.

## Tests / build

```bash
npm run build
npm test
```
The e2e suite boots the real Nest app on a random port and verifies auth
rejection, notification delivery, internal-key enforcement and health.
