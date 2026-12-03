import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Post,
  UnauthorizedException,
} from '@nestjs/common';
import { EventsGateway } from './events.gateway';
import { runtimeConfig } from './config';

@Controller()
export class InternalController {
  constructor(private readonly gateway: EventsGateway) {}

  @Get('health')
  health() {
    return {
      status: 'ok',
      service: 'faraz-realtime',
      connections: this.gateway.connectionCount(),
      time: new Date().toISOString(),
    };
  }

  @Get('internal/online')
  online(@Headers('x-internal-key') key: string | undefined) {
    if (!key || key !== runtimeConfig.internalKey) {
      throw new UnauthorizedException('invalid internal key');
    }
    return {
      connections: this.gateway.connectionCount(),
      users: this.gateway.onlineUserIds(),
    };
  }

  @Post('internal/notify')
  @HttpCode(202)
  notify(
    @Headers('x-internal-key') key: string | undefined,
    @Body()
    body: {
      user_id?: string;
      title?: string;
      body?: string;
      category?: string;
      event?: string;
      data?: Record<string, unknown>;
    },
  ) {
    if (!key || key !== runtimeConfig.internalKey) {
      throw new UnauthorizedException('invalid internal key');
    }
    if (!body?.user_id) {
      return { ok: false, delivered: 0, reason: 'user_id is required' };
    }
    const delivered = this.gateway.pushToUser(body.user_id, {
      type: body.event || 'notification',
      data: {
        user_id: body.user_id,
        title: body.title || '',
        body: body.body || '',
        category: body.category || 'system',
        ...(body.data || {}),
        created_at: new Date().toISOString(),
      },
    });
    return { ok: true, delivered };
  }

  @Post('internal/broadcast')
  @HttpCode(202)
  broadcast(
    @Headers('x-internal-key') key: string | undefined,
    @Body() body: { event?: string; data?: Record<string, unknown> },
  ) {
    if (!key || key !== runtimeConfig.internalKey) {
      throw new UnauthorizedException('invalid internal key');
    }
    const delivered = this.gateway.broadcast({
      type: body?.event || 'broadcast',
      data: { ...(body?.data || {}), created_at: new Date().toISOString() },
    });
    return { ok: true, delivered };
  }
}
