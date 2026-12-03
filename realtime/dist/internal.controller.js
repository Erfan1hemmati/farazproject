"use strict";
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
var __metadata = (this && this.__metadata) || function (k, v) {
    if (typeof Reflect === "object" && typeof Reflect.metadata === "function") return Reflect.metadata(k, v);
};
var __param = (this && this.__param) || function (paramIndex, decorator) {
    return function (target, key) { decorator(target, key, paramIndex); }
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.InternalController = void 0;
const common_1 = require("@nestjs/common");
const events_gateway_1 = require("./events.gateway");
const config_1 = require("./config");
let InternalController = class InternalController {
    gateway;
    constructor(gateway) {
        this.gateway = gateway;
    }
    health() {
        return {
            status: 'ok',
            service: 'faraz-realtime',
            connections: this.gateway.connectionCount(),
            time: new Date().toISOString(),
        };
    }
    online(key) {
        if (!key || key !== config_1.runtimeConfig.internalKey) {
            throw new common_1.UnauthorizedException('invalid internal key');
        }
        return {
            connections: this.gateway.connectionCount(),
            users: this.gateway.onlineUserIds(),
        };
    }
    notify(key, body) {
        if (!key || key !== config_1.runtimeConfig.internalKey) {
            throw new common_1.UnauthorizedException('invalid internal key');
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
    broadcast(key, body) {
        if (!key || key !== config_1.runtimeConfig.internalKey) {
            throw new common_1.UnauthorizedException('invalid internal key');
        }
        const delivered = this.gateway.broadcast({
            type: body?.event || 'broadcast',
            data: { ...(body?.data || {}), created_at: new Date().toISOString() },
        });
        return { ok: true, delivered };
    }
};
exports.InternalController = InternalController;
__decorate([
    (0, common_1.Get)('health'),
    __metadata("design:type", Function),
    __metadata("design:paramtypes", []),
    __metadata("design:returntype", void 0)
], InternalController.prototype, "health", null);
__decorate([
    (0, common_1.Get)('internal/online'),
    __param(0, (0, common_1.Headers)('x-internal-key')),
    __metadata("design:type", Function),
    __metadata("design:paramtypes", [String]),
    __metadata("design:returntype", void 0)
], InternalController.prototype, "online", null);
__decorate([
    (0, common_1.Post)('internal/notify'),
    (0, common_1.HttpCode)(202),
    __param(0, (0, common_1.Headers)('x-internal-key')),
    __param(1, (0, common_1.Body)()),
    __metadata("design:type", Function),
    __metadata("design:paramtypes", [String, Object]),
    __metadata("design:returntype", void 0)
], InternalController.prototype, "notify", null);
__decorate([
    (0, common_1.Post)('internal/broadcast'),
    (0, common_1.HttpCode)(202),
    __param(0, (0, common_1.Headers)('x-internal-key')),
    __param(1, (0, common_1.Body)()),
    __metadata("design:type", Function),
    __metadata("design:paramtypes", [String, Object]),
    __metadata("design:returntype", void 0)
], InternalController.prototype, "broadcast", null);
exports.InternalController = InternalController = __decorate([
    (0, common_1.Controller)(),
    __metadata("design:paramtypes", [events_gateway_1.EventsGateway])
], InternalController);
//# sourceMappingURL=internal.controller.js.map