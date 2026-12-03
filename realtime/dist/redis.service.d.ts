import { OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { EventsGateway } from './events.gateway';
export declare class RedisService implements OnModuleInit, OnModuleDestroy {
    private readonly gateway;
    private readonly logger;
    private subscriber?;
    constructor(gateway: EventsGateway);
    onModuleInit(): void;
    onModuleDestroy(): Promise<void>;
}
