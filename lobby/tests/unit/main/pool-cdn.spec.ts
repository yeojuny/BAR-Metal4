// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { beforeEach, describe, expect, it, vi } from "vitest";

const { mockExtract7z, mockMkdir, mockRm, mockStatfs, mockStart } = vi.hoisted(() => ({
    mockExtract7z: vi.fn().mockResolvedValue(undefined),
    mockMkdir: vi.fn().mockResolvedValue(undefined),
    mockRm: vi.fn().mockResolvedValue(undefined),
    mockStatfs: vi.fn(),
    mockStart: vi.fn(),
}));

vi.mock("node-downloader-helper", () => ({
    DownloaderHelper: class {
        private readonly handlers = new Map<string, (stats: { downloaded: number; total: number; progress: number }) => void>();

        public on(event: string, callback: (stats: { downloaded: number; total: number; progress: number }) => void) {
            this.handlers.set(event, callback);
        }

        public async start() {
            mockStart();
            this.handlers.get("progress.throttled")?.({ downloaded: 64, total: 128, progress: 50 });
        }
    },
}));
vi.mock("@main/config/app", () => ({
    getAssetsPath: () => "/assets",
    getPoolPath: () => "/assets/pool",
}));
vi.mock("fs", () => {
    const promises = { mkdir: mockMkdir, rm: mockRm, statfs: mockStatfs };
    return { default: { promises }, promises };
});
vi.mock("@main/utils/extract-7z", () => ({ extract7z: mockExtract7z }));
vi.mock("@main/utils/file", () => ({ fileExists: vi.fn().mockResolvedValue(false) }));
vi.mock("@main/services/config.service", () => {
    return {
        configService: {
            getConfig: vi.fn(() => ({ initialPoolDataUrl: "https://pool-init.beyondallreason.dev" })),
        },
    };
});

import { PoolCdnDownloader } from "@main/content/game/pool-cdn";

describe("PoolCdnDownloader", () => {
    const FLOOR = 2 * 1024 ** 3;

    beforeEach(() => {
        vi.clearAllMocks();
        mockStatfs.mockReset().mockResolvedValue({ bsize: 1, bavail: FLOOR });
    });

    it("refuses pool acquisition one byte below the floor without starting download or writing, then retries at the floor", async () => {
        const downloader = new PoolCdnDownloader();
        const shortfall = vi.fn();
        const downloadStarted = vi.fn();
        downloader.onInsufficientSpace.add(shortfall);
        downloader.onDownloadStart.add(downloadStarted);
        mockStatfs.mockResolvedValueOnce({ bsize: 1, bavail: FLOOR - 1, bfree: FLOOR });

        await expect(downloader.preloadPoolData()).rejects.toThrow("Not enough free space");
        expect(mockStatfs).toHaveBeenCalledExactlyOnceWith("/assets");
        expect(shortfall).toHaveBeenCalledExactlyOnceWith({ path: "/assets", freeBytes: FLOOR - 1, neededBytes: FLOOR });
        expect(mockMkdir).not.toHaveBeenCalled();
        expect(mockStart).not.toHaveBeenCalled();
        expect(mockExtract7z).not.toHaveBeenCalled();
        expect(mockRm).not.toHaveBeenCalled();
        expect(downloadStarted).not.toHaveBeenCalled();

        await expect(downloader.preloadPoolData()).resolves.toBeUndefined();
        expect(mockStart).toHaveBeenCalledTimes(1);
        expect(downloadStarted).toHaveBeenCalledTimes(1);
        expect(mockExtract7z).toHaveBeenCalledExactlyOnceWith("/assets/data.7z", "/assets/pool");
        expect(mockRm).toHaveBeenCalledExactlyOnceWith("/assets/data.7z");
        expect(shortfall).toHaveBeenCalledTimes(1);
    });
    it("publishes a pool download before a resumed transfer emits its first progress event", async () => {
        const downloader = new PoolCdnDownloader();
        const startedDownloads: Array<{ name: string; currentBytes: number; totalBytes: number }> = [];
        const progressed: Array<{ name: string; currentBytes: number; totalBytes: number }> = [];
        downloader.onDownloadStart.add((downloadInfo) => startedDownloads.push({ ...downloadInfo }));
        downloader.onDownloadProgress.add((downloadInfo) => progressed.push({ ...downloadInfo }));

        await downloader.preloadPoolData();

        expect(startedDownloads).toHaveLength(1);
        expect(startedDownloads[0]).toMatchObject({ name: "pool-data", currentBytes: 0, totalBytes: 1 });
        expect(progressed).toEqual(expect.arrayContaining([expect.objectContaining({ name: "pool-data", currentBytes: 64, totalBytes: 128 })]));
    });
});
