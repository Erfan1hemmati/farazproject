import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import Redis from 'ioredis';
import { runtimeConfig } from './config';
import { EventsGateway } from './events.gateway';

/**
 * Optional Redis bridge. When REDIS_URL is configured, events published by any
 * backend to `hamafza:events` are forwarded to connected WebSocket clients.
 */
@Injectable()
export class RedisService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(RedisService.name);
  private subscriber?: Redis;

  constructor(private readonly gateway: EventsGateway) {}

  onModuleInit(): void {
    if (!runtimeConfig.redisUrl) {
      this.logger.log('REDIS_URL not set; Redis bridge disabled');
      return;
    }
    this.subscriber = new Redis(runtimeConfig.redisUrl, {
      lazyConnect: true,
      maxRetriesPerRequest: 1,
      retryStrategy: (times) => Math.min(times * 500, 5000),
    });
    this.subscriber.on('error', (error) => {
      this.logger.warn(`redis error: ${error.message}`);
    });
    this.subscriber
      .connect()
      .then(() => this.subscriber?.subscribe('hamafza:events'))
      .then(() => this.logger.log('subscribed to hamafza:events'))
      .catch((error) => this.logger.warn(`redis bridge unavailable: ${error.message}`));
    this.subscriber.on('message', (_channel, raw) => {
      try {
        const payload = JSON.parse(raw);
        if (payload?.user_id) {
          this.gateway.pushToUser(payload.user_id, {
            type: payload.event || 'notification',
            data: payload,
          });
        } else {
          this.gateway.broadcast({ type: payload.event || 'broadcast', data: payload });
        }
      } catch (error) {
        this.logger.warn(`invalid redis event: ${error}`);
      }
    });
  }

  async onModuleDestroy(): Promise<void> {
    await this.subscriber?.quit().catch(() => undefined);
  }
}
