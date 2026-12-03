import { OnGatewayConnection, OnGatewayDisconnect } from '@nestjs/websockets';
import { IncomingMessage } from 'http';
import { Server, WebSocket } from 'ws';
interface AuthedSocket extends WebSocket {
    userId?: string;
}
export declare class EventsGateway implements OnGatewayConnection, OnGatewayDisconnect {
    server: Server;
    private readonly logger;
    private readonly clients;
    handleConnection(client: AuthedSocket, req: IncomingMessage): void;
    handleDisconnect(client: AuthedSocket): void;
    pushToUser(userId: string, event: Record<string, unknown>): number;
    broadcast(event: Record<string, unknown>): number;
    connectionCount(): number;
    onlineUserIds(): string[];
    private send;
}
export {};
