import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import { Logger } from '@nestjs/common';
import { IncomingMessage } from 'http';
import * as jwt from 'jsonwebtoken';
import { Server, WebSocket } from 'ws';
import { runtimeConfig } from './config';

interface AuthedSocket extends WebSocket {
  userId?: string;
}

@WebSocketGateway({ path: '/ws' })
export class EventsGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  private readonly logger = new Logger(EventsGateway.name);
  private readonly clients = new Map<string, Set<AuthedSocket>>();

  handleConnection(client: AuthedSocket, req: IncomingMessage): void {
    try {
      const url = new URL(req.url || '/ws', 'http://localhost');
      const token = url.searchParams.get('token') || '';
      if (!token) {
        client.close(4001, 'missing token');
        return;
      }
      const payload = jwt.verify(token, runtimeConfig.jwtSecret) as jwt.JwtPayload;
      if (!payload || payload.type !== 'access' || !payload.sub) {
        client.close(4001, 'invalid token');
        return;
      }
      client.userId = payload.sub;
      const set = this.clients.get(payload.sub) || new Set<AuthedSocket>();
      set.add(client);
      this.clients.set(payload.sub, set);
      this.logger.log(`client connected: ${payload.sub} (${set.size} sockets)`);
      this.send(client, {
        type: 'connected',
        data: { user_id: payload.sub, server_time: new Date().toISOString() },
      });
      client.on('message', (raw) => {
        try {
          const message = JSON.parse(raw.toString());
          if (message?.type === 'ping') {
            this.send(client, { type: 'pong', data: { at: new Date().toISOString() } });
          }
          if (message?.type === 'subscribe' && message.channel) {
            this.send(client, { type: 'subscribed', data: { channel: message.channel } });
          }
        } catch {
          // ignore malformed client payloads
        }
      });
      client.on('error', () => undefined);
    } catch (error) {
      this.logger.warn(`rejected websocket connection: ${error}`);
      client.close(4001, 'unauthorized');
    }
  }

  handleDisconnect(client: AuthedSocket): void {
    if (!client.userId) return;
    const set = this.clients.get(client.userId);
    if (set) {
      set.delete(client);
      if (set.size === 0) this.clients.delete(client.userId);
    }
    this.logger.log(`client disconnected: ${client.userId}`);
  }

  pushToUser(userId: string, event: Record<string, unknown>): number {
    const set = this.clients.get(userId);
    if (!set || set.size === 0) return 0;
    let sent = 0;
    for (const client of set) {
      if (client.readyState === WebSocket.OPEN) {
        this.send(client, event);
        sent += 1;
      }
    }
    return sent;
  }

  broadcast(event: Record<string, unknown>): number {
    let sent = 0;
    for (const set of this.clients.values()) {
      for (const client of set) {
        if (client.readyState === WebSocket.OPEN) {
          this.send(client, event);
          sent += 1;
        }
      }
    }
    return sent;
  }

  connectionCount(): number {
    let count = 0;
    for (const set of this.clients.values()) count += set.size;
    return count;
  }

  onlineUserIds(): string[] {
    return [...this.clients.keys()];
  }

  private send(client: WebSocket, event: Record<string, unknown>): void {
    try {
      client.send(JSON.stringify(event));
    } catch {
      // client may have gone away between the readyState check and send
    }
  }
}
