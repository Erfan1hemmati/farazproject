import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { WsAdapter } from '@nestjs/platform-ws';
import { AddressInfo } from 'net';
import * as jwt from 'jsonwebtoken';
import WebSocket from 'ws';
import { AppModule } from '../src/app.module';
import { runtimeConfig } from '../src/config';

describe('Realtime gateway (e2e)', () => {
  let app: INestApplication;
  let httpUrl: string;
  let wsUrl: string;
  const userId = 'test-user-123';

  beforeAll(async () => {
    process.env.JWT_SECRET = runtimeConfig.jwtSecret;
    process.env.REALTIME_INTERNAL_KEY = runtimeConfig.internalKey;
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = moduleRef.createNestApplication();
    app.useWebSocketAdapter(new WsAdapter(app));
    await app.listen(0, '127.0.0.1');
    const address = app.getHttpServer().address() as AddressInfo;
    httpUrl = `http://127.0.0.1:${address.port}`;
    wsUrl = `ws://127.0.0.1:${address.port}/ws`;
  });

  afterAll(async () => {
    await app.close();
  });

  it('rejects connections without a token', async () => {
    await new Promise<void>((resolve, reject) => {
      const socket = new WebSocket(wsUrl);
      socket.on('close', (code) => {
        try {
          expect(code).toBe(4001);
          resolve();
        } catch (error) {
          reject(error);
        }
      });
      socket.on('error', () => undefined);
    });
  });

  it('delivers a notification to the authenticated user', async () => {
    const token = jwt.sign(
      { sub: userId, type: 'access', role: 'user' },
      runtimeConfig.jwtSecret,
      { expiresIn: '1h' },
    );
    const socket = new WebSocket(`${wsUrl}?token=${token}`);

    await new Promise<void>((resolve, reject) => {
      const timeout = setTimeout(() => reject(new Error('connection timed out')), 5000);
      const onMessage = (raw: WebSocket.RawData) => {
        const event = JSON.parse(raw.toString());
        if (event.type === 'connected') {
          clearTimeout(timeout);
          socket.off('message', onMessage);
          resolve();
        }
      };
      socket.on('message', onMessage);
      socket.on('error', reject);
    });

    const notification = new Promise<any>((resolve, reject) => {
      const timeout = setTimeout(() => reject(new Error('notification not received')), 5000);
      socket.on('message', (raw) => {
        const event = JSON.parse(raw.toString());
        if (event.type === 'notification') {
          clearTimeout(timeout);
          resolve(event);
        }
      });
    });

    const response = await fetch(`${httpUrl}/internal/notify`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-internal-key': runtimeConfig.internalKey,
      },
      body: JSON.stringify({
        user_id: userId,
        title: 'گزارش شهری تو به‌روزرسانی شد',
        body: 'وضعیت گزارش تغییر کرد.',
        category: 'report',
      }),
    });
    expect(response.status).toBe(202);
    const result = (await response.json()) as { delivered: number };
    expect(result.delivered).toBe(1);

    const event = await notification;
    expect(event.data.title).toContain('گزارش');
    expect(event.data.user_id).toBe(userId);
    socket.close();
  });

  it('rejects internal calls with a wrong key', async () => {
    const response = await fetch(`${httpUrl}/internal/notify`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-internal-key': 'wrong' },
      body: JSON.stringify({ user_id: userId }),
    });
    expect(response.status).toBe(401);
  });

  it('exposes a health check', async () => {
    const response = await fetch(`${httpUrl}/health`);
    expect(response.status).toBe(200);
    const body = (await response.json()) as { status: string };
    expect(body.status).toBe('ok');
  });
});
