"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
require("reflect-metadata");
const common_1 = require("@nestjs/common");
const core_1 = require("@nestjs/core");
const platform_ws_1 = require("@nestjs/platform-ws");
const app_module_1 = require("./app.module");
const config_1 = require("./config");
async function bootstrap() {
    const app = await core_1.NestFactory.create(app_module_1.AppModule, {
        cors: { origin: config_1.runtimeConfig.corsOrigin },
    });
    app.useWebSocketAdapter(new platform_ws_1.WsAdapter(app));
    await app.listen(config_1.runtimeConfig.port, '0.0.0.0');
    common_1.Logger.log(`FARAZ realtime gateway running on http://localhost:${config_1.runtimeConfig.port} (ws://localhost:${config_1.runtimeConfig.port}/ws)`, 'Bootstrap');
}
bootstrap();
//# sourceMappingURL=main.js.map