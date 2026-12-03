import { EventsGateway } from './events.gateway';
export declare class InternalController {
    private readonly gateway;
    constructor(gateway: EventsGateway);
    health(): {
        status: string;
        service: string;
        connections: number;
        time: string;
    };
    online(key: string | undefined): {
        connections: number;
        users: string[];
    };
    notify(key: string | undefined, body: {
        user_id?: string;
        title?: string;
        body?: string;
        category?: string;
        event?: string;
        data?: Record<string, unknown>;
    }): {
        ok: boolean;
        delivered: number;
        reason: string;
    } | {
        ok: boolean;
        delivered: number;
        reason?: undefined;
    };
    broadcast(key: string | undefined, body: {
        event?: string;
        data?: Record<string, unknown>;
    }): {
        ok: boolean;
        delivered: number;
    };
}
