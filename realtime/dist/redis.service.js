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
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
var RedisService_1;
Object.defineProperty(exports, "__esModule", { value: true });
exports.RedisService = void 0;
const common_1 = require("@nestjs/common");
const ioredis_1 = __importDefault(require("ioredis"));
const config_1 = require("./config");
const events_gateway_1 = require("./events.gateway");
let RedisService = RedisService_1 = class RedisService {
    gateway;
    logger = new common_1.Logger(RedisService_1.name);
    subscriber;
    constructor(gateway) {
        this.gateway = gateway;
    }
    onModuleInit() {
        if (!config_1.runtimeConfig.redisUrl) {
            this.logger.log('REDIS_URL not set; Redis bridge disabled');
            return;
        }
        this.subscriber = new ioredis_1.default(config_1.runtimeConfig.redisUrl, {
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
                }
                else {
                    this.gateway.broadcast({ type: payload.event || 'broadcast', data: payload });
                }
            }
            catch (error) {
                this.logger.warn(`invalid redis event: ${error}`);
            }
        });
    }
    async onModuleDestroy() {
        await this.subscriber?.quit().catch(() => undefined);
    }
};
exports.RedisService = RedisService;
exports.RedisService = RedisService = RedisService_1 = __decorate([
    (0, common_1.Injectable)(),
    __metadata("design:paramtypes", [events_gateway_1.EventsGateway])
], RedisService);
//# sourceMappingURL=redis.service.js.map