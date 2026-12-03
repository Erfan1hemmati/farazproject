export declare function env(key: string, fallback?: string): string;
export declare const runtimeConfig: {
    readonly port: number;
    readonly jwtSecret: string;
    readonly internalKey: string;
    readonly redisUrl: string;
    readonly corsOrigin: string;
};
