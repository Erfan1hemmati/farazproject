"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
var __metadata = (this && this.__metadata) || function (k, v) {
    if (typeof Reflect === "object" && typeof Reflect.metadata === "function") return Reflect.metadata(k, v);
};
var EventsGateway_1;
Object.defineProperty(exports, "__esModule", { value: true });
exports.EventsGateway = void 0;
const websockets_1 = require("@nestjs/websockets");
const common_1 = require("@nestjs/common");
const jwt = __importStar(require("jsonwebtoken"));
const ws_1 = require("ws");
const config_1 = require("./config");
let EventsGateway = EventsGateway_1 = class EventsGateway {
    server;
    logger = new common_1.Logger(EventsGateway_1.name);
    clients = new Map();
    handleConnection(client, req) {
        try {
            const url = new URL(req.url || '/ws', 'http://localhost');
            const token = url.searchParams.get('token') || '';
            if (!token) {
                client.close(4001, 'missing token');
                return;
            }
            const payload = jwt.verify(token, config_1.runtimeConfig.jwtSecret);
            if (!payload || payload.type !== 'access' || !payload.sub) {
                client.close(4001, 'invalid token');
                return;
            }
            client.userId = payload.sub;
            const set = this.clients.get(payload.sub) || new Set();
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
                }
                catch {
                }
            });
            client.on('error', () => undefined);
        }
        catch (error) {
            this.logger.warn(`rejected websocket connection: ${error}`);
            client.close(4001, 'unauthorized');
        }
    }
    handleDisconnect(client) {
        if (!client.userId)
            return;
        const set = this.clients.get(client.userId);
        if (set) {
            set.delete(client);
            if (set.size === 0)
                this.clients.delete(client.userId);
        }
        this.logger.log(`client disconnected: ${client.userId}`);
    }
    pushToUser(userId, event) {
        const set = this.clients.get(userId);
        if (!set || set.size === 0)
            return 0;
        let sent = 0;
        for (const client of set) {
            if (client.readyState === ws_1.WebSocket.OPEN) {
                this.send(client, event);
                sent += 1;
            }
        }
        return sent;
    }
    broadcast(event) {
        let sent = 0;
        for (const set of this.clients.values()) {
            for (const client of set) {
                if (client.readyState === ws_1.WebSocket.OPEN) {
                    this.send(client, event);
                    sent += 1;
                }
            }
        }
        return sent;
    }
    connectionCount() {
        let count = 0;
        for (const set of this.clients.values())
            count += set.size;
        return count;
    }
    onlineUserIds() {
        return [...this.clients.keys()];
    }
    send(client, event) {
        try {
            client.send(JSON.stringify(event));
        }
        catch {
        }
    }
};
exports.EventsGateway = EventsGateway;
__decorate([
    (0, websockets_1.WebSocketServer)(),
    __metadata("design:type", ws_1.Server)
], EventsGateway.prototype, "server", void 0);
exports.EventsGateway = EventsGateway = EventsGateway_1 = __decorate([
    (0, websockets_1.WebSocketGateway)({ path: '/ws' })
], EventsGateway);
//# sourceMappingURL=events.gateway.js.map