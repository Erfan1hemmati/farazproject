import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { WsAdapter } from '@nestjs/platform-ws';
import { AppModule } from './app.module';
import { runtimeConfig } from './config';

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create(AppModule, {
    cors: { origin: runtimeConfig.corsOrigin },
  });
  app.useWebSocketAdapter(new WsAdapter(app));
  await app.listen(runtimeConfig.port, '0.0.0.0');
  Logger.log(
    `FARAZ realtime gateway running on http://localhost:${runtimeConfig.port} (ws://localhost:${runtimeConfig.port}/ws)`,
    'Bootstrap',
  );
}

bootstrap();
