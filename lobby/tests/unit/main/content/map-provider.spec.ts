// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { beforeEach, describe, expect, it, vi } from "vitest";

// path.join decides the separator, so nothing here may assume which one it used.
const { dir, parser, checksums, gate, basename } = vi.hoisted(() => {
    const dir = new Set<string>();
    const parser = { unreadable: new Set<string>(), parsed: [] as string[] };
    // Mirrors the real lock rather than asserting it was consulted: held work runs inside, and the order
    // it ran in is what the removal test checks.
    const checksums = {
        calc: vi.fn(),
        events: [] as string[],
        hold: async <T>(work: () => Promise<T>) => {
            checksums.events.push("held");
            try {
                return await work();
            } finally {
                checksums.events.push("released");
            }
        },
    };
    // Lets a test hold a parse open so a second sync can be started while the first is mid-pass.
    const gate: { held: Promise<void> | null } = { held: null };

    return { dir, parser, checksums, gate, basename: (filePath: string) => filePath.split(/[\\/]/).pop() ?? filePath };
});

vi.mock("@main/config/app", () => ({ getMapsPaths: () => ["/maps"], STATE_PATH: undefined }));
vi.mock("@main/utils/logger", () => ({
    logger: () => ({ debug: vi.fn(), info: vi.fn(), warn: vi.fn(), error: vi.fn() }),
}));
vi.mock("chokidar", () => ({
    default: { watch: () => ({ on: () => ({ on: () => ({}) }), close: vi.fn() }) },
}));
vi.mock("@main/utils/checksums", () => ({ calcChecksum: checksums.calc, holdChecksums: checksums.hold }));
vi.mock("@main/content/engine/engine-provider", () => ({ engineProvider: { getDefaultEngine: () => undefined, onDownloadComplete: { add: vi.fn() } } }));
vi.mock("$/map-parser/ultrasimple-map-parser", () => ({
    UltraSimpleMapParser: class {
        async parseMap(filePath: string) {
            const fileName = basename(filePath);
            if (gate.held) {
                await gate.held;
            }
            if (parser.unreadable.has(fileName)) {
                throw new Error(`cannot read ${fileName}`);
            }
            parser.parsed.push(fileName);

            return { springName: fileName.replace(".sd7", ""), fileName, fileNameWithExt: fileName };
        }
    },
}));
vi.mock("fs", () => ({
    promises: {
        readdir: async (path: string) => {
            if (path !== "/maps") {
                throw new Error("ENOENT");
            }

            return [...dir];
        },
        stat: async () => ({ dev: 1n, ino: 1n, size: 0n, mtimeNs: 1n, ctimeNs: 1n }),
        rm: async (path: string) => {
            checksums.events.push("deleted");
            dir.delete(basename(path));
        },
        mkdir: vi.fn().mockResolvedValue(undefined),
    },
}));
vi.mock("@main/content/pr-downloader", () => ({
    PrDownloaderAPI: class {
        public currentDownloads: unknown[] = [];
        public availableVersions = new Map();
        public onDownloadComplete = { dispatch: vi.fn(), add: vi.fn(), addOnce: vi.fn() };
        public async init() {
            return this;
        }
    },
}));

import { MapProvider } from "@main/content/maps/map-provider";

function hold() {
    let release!: () => void;
    gate.held = new Promise<void>((resolve) => {
        release = resolve;
    });

    return () => {
        gate.held = null;
        release();
    };
}

describe("MapProvider map index", () => {
    let provider: MapProvider;

    beforeEach(() => {
        dir.clear();
        parser.unreadable.clear();
        parser.parsed.length = 0;
        checksums.events.length = 0;
        gate.held = null;
        provider = new MapProvider();
    });

    it("registers what is on disk and reports it", async () => {
        dir.add("quicksilver.sd7");
        const added: string[] = [];
        provider.onMapAdded.add((springName) => added.push(springName));

        await provider.syncMaps();

        expect(provider.isVersionInstalled("quicksilver")).toBe(true);
        expect(added).toEqual(["quicksilver"]);
    });

    it.each(["alpha.sd7", "beta.sd7"])("keeps the map installed if alias %s disappears", async (removed) => {
        const parseName = vi.spyOn(provider as unknown as { getMapNameFromFile: (p: string) => Promise<string> }, "getMapNameFromFile").mockResolvedValue("Shared 1.0");
        const added: string[] = [];
        const deleted: string[] = [];
        provider.onMapAdded.add(name => added.push(name));
        provider.onMapDeleted.add(name => deleted.push(name));
        dir.add("alpha.sd7");
        dir.add("beta.sd7");
        await provider.syncMaps();
        expect(added).toEqual(["Shared 1.0"]);
        dir.delete(removed);
        await provider.syncMaps();
        await provider.syncMaps();
        expect(deleted).toEqual([]);
        expect(provider.isVersionInstalled("Shared 1.0")).toBe(true);
        expect(provider.mapNameFileNameLookup["Shared 1.0"]).toBe([...dir][0]);
        expect(parseName).toHaveBeenCalledTimes(2);
        dir.clear();
        await provider.syncMaps();
        expect(deleted).toEqual(["Shared 1.0"]);
    });

    it("keeps logical installation stable when an archive is renamed in one pass", async () => {
        vi.spyOn(provider as unknown as { getMapNameFromFile: (p: string) => Promise<string> }, "getMapNameFromFile").mockResolvedValue("Shared");
        const added = vi.fn();
        const deleted = vi.fn();
        provider.onMapAdded.add(added);
        provider.onMapDeleted.add(deleted);
        dir.add("old.sd7");
        await provider.syncMaps();
        dir.delete("old.sd7");
        dir.add("new.sd7");
        await provider.syncMaps();
        expect(added).toHaveBeenCalledTimes(1);
        expect(deleted).not.toHaveBeenCalled();
        expect(provider.mapNameFileNameLookup["Shared"]).toBe("new.sd7");
    });

    it("drops what has gone and reports it", async () => {
        dir.add("quicksilver.sd7");
        await provider.syncMaps();

        const deleted: string[] = [];
        provider.onMapDeleted.add((springName) => deleted.push(springName));
        dir.delete("quicksilver.sd7");
        await provider.syncMaps();

        expect(provider.isVersionInstalled("quicksilver")).toBe(false);
        expect(deleted).toEqual(["quicksilver"]);
    });

    it("identifies each file only once across repeated syncs", async () => {
        dir.add("quicksilver.sd7");

        await provider.syncMaps();
        await provider.syncMaps();

        expect(parser.parsed).toEqual(["quicksilver.sd7"]);
    });

    // Must resolve on a pass that began after the caller asked - an earlier one may have listed the
    // directory already.
    it("waits for a pass that starts after the caller asked, not one already running", async () => {
        dir.add("first.sd7");
        const release = hold();
        const firstSync = provider.syncMaps();

        dir.add("second.sd7");
        const secondSync = provider.syncMaps();
        release();

        await secondSync;

        expect(provider.isVersionInstalled("second")).toBe(true);
        await firstSync;
    });

    it("never runs two passes at once", async () => {
        dir.add("a.sd7");
        dir.add("b.sd7");
        let inFlight = 0;
        let peak = 0;
        const observed = vi.spyOn(provider as unknown as { getMapNameFromFile: (p: string) => Promise<string> }, "getMapNameFromFile");
        observed.mockImplementation(async (filePath: string) => {
            inFlight++;
            peak = Math.max(peak, inFlight);
            await Promise.resolve();
            inFlight--;

            return basename(filePath).replace(".sd7", "");
        });

        await Promise.all([provider.syncMaps(), provider.syncMaps(), provider.syncMaps()]);

        expect(peak).toBe(1);
    });

    // A sync triggered by one finished download can reach another that is still being written.
    it("leaves a file it cannot identify alone rather than deleting it", async () => {
        dir.add("half-written.sd7");
        parser.unreadable.add("half-written.sd7");

        await provider.syncMaps();

        expect(dir.has("half-written.sd7")).toBe(true);
        expect(provider.isVersionInstalled("half-written")).toBe(false);
    });

    it("picks up a file once it becomes readable", async () => {
        dir.add("half-written.sd7");
        parser.unreadable.add("half-written.sd7");
        await provider.syncMaps();

        parser.unreadable.clear();
        await provider.syncMaps();

        expect(provider.isVersionInstalled("half-written")).toBe(true);
    });

    // The engine holds an archive open while checksumming it, so unlinking it first fails on Windows. The
    // deletion has to happen while the checksum queue is held, not merely after a wait on it.
    it("deletes the map file with the checksum queue held", async () => {
        dir.add("quicksilver.sd7");
        await provider.syncMaps();
        await provider.uninstallVersion("quicksilver");

        const deletedAt = checksums.events.indexOf("deleted");

        expect(checksums.events[0]).toBe("held");
        expect(deletedAt).toBeGreaterThan(0);
        expect(deletedAt).toBeLessThan(checksums.events.indexOf("released"));
        expect(dir.has("quicksilver.sd7")).toBe(false);
        expect(provider.isVersionInstalled("quicksilver")).toBe(false);
    });

    it("refuses to remove a map it has no file for", async () => {
        await expect(provider.uninstallVersion("never installed")).rejects.toThrow("No installed map file");
    });
});
