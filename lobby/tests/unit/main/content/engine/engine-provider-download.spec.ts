// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import fs from "node:fs/promises";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import { gzipSync } from "node:zlib";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { EngineProvider } from "@main/content/engine/engine-provider";

const deps = vi.hoisted(() => ({
    dir: "",
    release: vi.fn(),
    extract: vi.fn(),
    native: vi.fn(),
    fetch: vi.fn((url: string) => fetch(url)),
}));
vi.mock("electron", () => ({ net: { fetch: deps.fetch } }));
vi.mock("@main/config/content-sources", () => ({ getEngineReleaseInfo: deps.release }));
vi.mock("@main/utils/extract-7z", () => ({ extract7z: deps.extract }));
vi.mock("@main/utils/checksums", () => ({ holdChecksums: vi.fn() }));
vi.mock("@main/game/packaged-runtime", () => ({ getNativeRuntimeForVersion: deps.native }));
vi.mock("@main/services/config.service", () => ({ configService: { getConfig: () => ({ defaultEngineVersion: version }) } }));
vi.mock("@main/config/app", () => ({ BUNDLED_ASSETS_PATH: undefined, getAssetsPath: () => deps.dir, getEnginePath: () => deps.dir }));

const originalPlatform = Object.getOwnPropertyDescriptor(process, "platform")!;
const version = "2026.10.23";
const bytes = Buffer.from("deterministic engine download fixture\n".repeat(4000));
let origin: string;
let resumeResponse: (() => void) | undefined;
let initialBytesSent: (() => void) | undefined;
let requested: string[];

const server = http.createServer((req, res) => {
    requested.push(req.url!);
    switch (req.url) {
        case "/healthy":
            res.writeHead(200, { "content-length": bytes.length });
            res.end(bytes);
            break;
        case "/gzip": {
            const encoded = gzipSync(bytes);
            res.writeHead(200, { "content-length": encoded.length, "content-encoding": "gzip" });
            res.end(encoded);
            break;
        }
        case "/interrupted":
            res.writeHead(200, { "content-length": bytes.length });
            res.write(bytes.subarray(0, 36_000), () => setTimeout(() => res.destroy(), 60));
            break;
        case "/paced":
            res.writeHead(200, { "content-length": bytes.length });
            resumeResponse = () => res.end(bytes.subarray(64_000));
            res.write(bytes.subarray(0, 64_000), () => initialBytesSent?.());
            break;
        default:
            res.writeHead(503);
            res.end("temporarily unavailable");
    }
});

beforeAll(async () => {
    await new Promise<void>((resolve) => {
        server.listen(0, "127.0.0.1", resolve);
    });
    const address = server.address();
    if (!address || typeof address === "string") throw new Error("Test HTTP server did not bind an IPv4 port.");
    origin = `http://127.0.0.1:${address.port}`;
});

afterAll(async () => {
    server.closeAllConnections();
    await new Promise<void>((resolve) => {
        server.close(() => resolve());
    });
});

function setPlatform(value: NodeJS.Platform) {
    Object.defineProperty(process, "platform", { ...originalPlatform, value });
}

beforeEach(async () => {
    requested = [];
    resumeResponse = undefined;
    initialBytesSent = undefined;
    deps.dir = await fs.mkdtemp(path.join(os.tmpdir(), "bar-engine-download-test-"));
    deps.release.mockReset();
    deps.fetch.mockClear();
    deps.native.mockReset();
    deps.extract.mockReset().mockImplementation(async (archive: string, destination: string) => {
        expect(await fs.readFile(archive)).toEqual(bytes);
        await fs.mkdir(path.join(destination, "AI", "Skirmish"), { recursive: true });
    });
    setPlatform("linux");
});

afterEach(async () => {
    Object.defineProperty(process, "platform", originalPlatform);
    await fs.rm(deps.dir, { recursive: true, force: true });
});

function mirrors(...urls: string[]) {
    deps.release.mockResolvedValueOnce({ filename: "engine.7z", size: bytes.length, mirrors: urls.map((url) => origin + url) });
}

describe("engine archive streaming", () => {
    it("writes bytes before the response ends, then publishes only the complete extraction", async () => {
        const firstChunk = new Promise<void>((resolve) => {
            initialBytesSent = resolve;
        });
        mirrors("/paced");
        const provider = new EngineProvider();
        const progress: Array<[number, number, string | undefined]> = [];
        provider.onDownloadProgress.add((info) => progress.push([info.currentBytes, info.totalBytes, info.phase]));
        const download = provider.downloadEngine(version);
        try {
            await firstChunk;
            await vi.waitFor(async () => {
                const [stage] = await fs.readdir(deps.dir);
                expect(stage).toMatch(/^\.bar-engine-download-/);
                const { size } = await fs.stat(path.join(deps.dir, stage, "engine.7z"));
                expect(size).toBeGreaterThan(0);
                expect(size).toBeLessThan(bytes.length);
                await expect(fs.access(path.join(deps.dir, version))).rejects.toMatchObject({ code: "ENOENT" });
            });
        } finally {
            resumeResponse?.();
            await expect(download).resolves.toBe(version);
        }
        expect(progress.at(-1)).toEqual([bytes.length, bytes.length, "extracting"]);
        expect(provider.isVersionInstalled(version)).toBe(true);
        expect(provider.currentDownloads).toEqual([]);
        expect(await fs.readdir(deps.dir)).toEqual([version]);
    });

    it("tries the next mirror after HTTP failure and a partial stream; signals each retry", async () => {
        mirrors("/unavailable", "/interrupted", "/healthy");
        const provider = new EngineProvider();
        const resets: number[] = [];
        provider.onDownloadRetry.add((info) => resets.push(info.currentBytes));
        await expect(provider.downloadEngine(version)).resolves.toBe(version);
        expect(requested).toEqual(["/unavailable", "/interrupted", "/healthy"]);
        expect(resets).toEqual([0, 0]);
        expect(deps.extract).toHaveBeenCalledOnce();
        expect(await fs.readdir(deps.dir)).toEqual([version]);
    });

    it("reports decoded byte totals rather than compressed Content-Length", async () => {
        mirrors("/gzip");
        const provider = new EngineProvider();
        const progress: Array<[number, number]> = [];
        provider.onDownloadProgress.add((info) => progress.push([info.currentBytes, info.totalBytes]));
        await expect(provider.downloadEngine(version)).resolves.toBe(version);
        expect(progress.at(-1)).toEqual([bytes.length, bytes.length]);
    });

    it("clears the partial archive and signals failure when mirrors are exhausted", async () => {
        mirrors("/interrupted");
        const provider = new EngineProvider();
        const failed = vi.fn();
        provider.onDownloadFail.add(failed);
        await expect(provider.downloadEngine(version)).rejects.toThrow("Failed to download engine");
        expect(failed).toHaveBeenCalledOnce();
        expect(provider.currentDownloads).toEqual([]);
        expect(deps.extract).not.toHaveBeenCalled();
        expect(await fs.readdir(deps.dir)).toEqual([]);
    });

    it("does not publish a partial engine or touch an existing version when extraction fails", async () => {
        mirrors("/healthy");
        const original = path.join(deps.dir, version);
        await fs.mkdir(original);
        await fs.writeFile(path.join(original, "existing"), "preserve");
        deps.extract.mockImplementationOnce(async (_archive, destination) => {
            await fs.mkdir(destination);
            await fs.writeFile(path.join(destination, "partial.bin"), bytes.subarray(0, 10));
            throw new Error("simulated extraction error");
        });
        const provider = new EngineProvider();
        const failed = vi.fn();
        provider.onDownloadFail.add(failed);
        await expect(provider.downloadEngine(version)).rejects.toThrow("simulated extraction error");
        expect(failed).toHaveBeenCalledOnce();
        expect(provider.currentDownloads).toEqual([]);
        expect(await fs.readdir(deps.dir)).toEqual([version]);
        expect(await fs.readdir(original)).toEqual(["existing"]);
    });

    it("does not obtain download metadata, transfer, or extract on the Darwin bundled-engine path", async () => {
        setPlatform("darwin");
        const provider = new EngineProvider();
        provider.availableVersions.set(version, { id: version, ais: [], installed: true });
        await expect(provider.downloadEngine()).resolves.toBe(version);
        expect(deps.native).toHaveBeenCalledExactlyOnceWith(version);
        expect(deps.release).not.toHaveBeenCalled();
        expect(deps.fetch).not.toHaveBeenCalled();
        expect(deps.extract).not.toHaveBeenCalled();
        expect(provider.currentDownloads).toEqual([]);
        expect(await fs.readdir(deps.dir)).toEqual([]);
    });
});
