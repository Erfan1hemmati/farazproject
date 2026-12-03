import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { EventsGateway } from './events.gateway';
import { InternalController } from './internal.controller';
import { RedisService } from './redis.service';

@Module({
  imports: [ConfigModule.forRoot({ isGlobal: true })],
  controllers: [InternalController],
  providers: [EventsGateway, RedisService],
})
export class AppModule {}
