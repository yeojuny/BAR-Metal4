// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { EventEmitter } from "node:events";
import type * as fsTypes from "node:fs";
import os from "node:os";
import path from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const fixture = vi.hoisted(() => ({ directory: "", failure: "", spawn: vi.fn(), checksum: vi.fn() }));
vi.mock("fs", async (importOriginal) => {
    const actual = await importOriginal<typeof fsTypes>();
    return {
        ...actual,
        writeFileSync: (...args: Parameters<typeof actual.writeFileSync>) => {
            if (fixture.failure === "write") {
                actual.writeFileSync(args[0], "incomplete", args[2]);
                throw new Error("injected write failure");
            }
            actual.writeFileSync(...args);
        },
        renameSync: (...args: Parameters<typeof actual.renameSync>) => {
            if (fixture.failure === "rename") throw new Error("injected rename failure");
            actual.renameSync(...args);
        },
    };
});
vi.mock("child_process", () => ({ spawn: fixture.spawn, execFile: vi.fn() }));
vi.mock("@main/config/app", () => ({
    STATE_PATH: undefined,
    WRITE_DATA_PATH: "",
    getAssetsPath: () => fixture.directory,
    getCaCertPath: () => "",
    getMapsPaths: () => [fixture.directory],
}));
vi.mock("@main/config/native-engine-runner", () => ({ resolvePrDownloaderPath: vi.fn() }));
vi.mock("@main/services/config.service", () => ({ configService: { getConfig: () => ({ springSettings: { ExampleDefault: 41 } }) } }));
vi.mock("@main/content/engine/engine-provider", () => ({ engineProvider: { getDefaultEngine: () => ({ id: "fixture", installed: true }) } }));
vi.mock("@main/utils/checksums", () => ({ calcChecksum: fixture.checksum, holdChecksums: vi.fn() }));
vi.mock("$/map-parser/ultrasimple-map-parser", () => ({ UltraSimpleMapParser: class {} }));
vi.mock("@main/content/content-write-coordinator", async (importOriginal) => ({
    ...(await importOriginal<typeof import("@main/content/content-write-coordinator")>()),
    withContentWrite: (_directory: string, work: (canonical: string) => unknown) => work(fixture.directory),
}));

import { PrDownloaderAPI } from "@main/content/pr-downloader";
import type { DownloadInfo } from "@main/content/downloads";
import { MapProvider } from "@main/content/maps/map-provider";
import { applyDefaultSpringsettings } from "@main/game/springsettings";

const fs = await vi.importActual<typeof fsTypes>("node:fs");

beforeEach(() => {
    fixture.directory = fs.mkdtempSync(path.join(os.tmpdir(), "bar-lobby-recovery-test-"));
    fixture.failure = "";
    fixture.checksum.mockClear();
});
afterEach(() => {
    fs.rmSync(fixture.directory, { recursive: true, force: true });
});

describe("saving default spring settings", () => {
    const existing = Buffer.from("# existing comment\r\nExampleKept = 17\r\n");
    const target = () => path.join(fixture.directory, "springsettings.cfg");

    it.each(["write", "rename"])("keeps original bytes and leaves no temporary files after a %s failure", (stage) => {
        fs.writeFileSync(target(), existing);
        fixture.failure = stage;

        if (process.platform === "darwin") {
            expect(() => applyDefaultSpringsettings(fixture.directory)).toThrow(`injected ${stage} failure`);
        } else {
            applyDefaultSpringsettings(fixture.directory); // non-Mac behavior: log, don't throw
        }

        expect(fs.readFileSync(target())).toEqual(existing);
        expect(fs.readdirSync(fixture.directory)).toEqual(["springsettings.cfg"]);
    });

    it("preserves saved settings and restrictive permissions on success", () => {
        fs.writeFileSync(target(), existing, { mode: 0o600 });
        const mode = fs.statSync(target()).mode & 0o777;
        applyDefaultSpringsettings(fixture.directory);

        const lines = fs.readFileSync(target(), "utf-8").split(/\r?\n/);
        expect(lines).toContain("ExampleKept = 17");
        expect(lines).toContain("ExampleDefault = 41");
        expect(fs.statSync(target()).mode & 0o777).toBe(mode);
        expect(fs.readdirSync(fixture.directory)).toEqual(["springsettings.cfg"]);
    });

    it("writes a new settings file", () => {
        applyDefaultSpringsettings(fixture.directory);
        expect(fs.readFileSync(target(), "utf-8")).toContain("ExampleDefault = 41");
    });

    it.skipIf(process.platform === "win32")("keeps the symlink and changes its target", () => {
        const actual = path.join(fixture.directory, "custom.cfg");
        fs.writeFileSync(actual, existing);
        fs.symlinkSync("custom.cfg", target());
        applyDefaultSpringsettings(fixture.directory);

        expect(fs.lstatSync(target()).isSymbolicLink()).toBe(true);
        expect(fs.readFileSync(actual, "utf-8")).toContain("ExampleDefault = 41");
    });
});

class TestDownloader extends PrDownloaderAPI<string, string> {
    protected override getPrdBinaryPath() {
        return "fixture-pr-downloader";
    }
    isVersionInstalled() {
        return false;
    }
    async uninstallVersion() {}
    run() {
        return this.downloadContent("map", ["Test map"]);
    }
}

describe("pr-downloader failed progress", () => {
    it.each(["nonzero close", "child error"])("removes only the failed transfer on %s", async (kind) => {
        const provider = new TestDownloader();
        const unrelated: DownloadInfo = { type: "map", id: "Test map", name: "Test map", currentBytes: 1, totalBytes: 2, progress: 0.5 };
        provider.currentDownloads.push(unrelated);
        const child = Object.assign(new EventEmitter(), { stdout: new EventEmitter(), stderr: new EventEmitter() });
        fixture.spawn.mockReturnValue(child);
        const failed = vi.fn(() => expect(provider.currentDownloads).toEqual([unrelated]));
        provider.onDownloadFail.add(failed);

        const result = provider.run();
        child.stdout.emit("data", Buffer.from("[Progress] 37/100"));
        const failedInfo = provider.currentDownloads[1];
        expect(failedInfo.currentBytes).toBe(37);

        const rejection = expect(result).rejects.toThrow(kind === "child error" ? "fixture process error" : "exited with code 12");
        if (kind === "child error") child.emit("error", new Error("fixture process error"));
        child.emit("close", 12, null);

        await rejection;
        expect(failed).toHaveBeenCalledExactlyOnceWith(failedInfo);
        expect(provider.currentDownloads).toEqual([unrelated]);
    });
});

describe("same-path map archive replacement", () => {
    it.each(["Delta", "Alpha"])("re-identifies replacement %s with identical pathname, size and mtime", async (name) => {
        const filename = path.join(fixture.directory, "test.sd7");
        const timestamp = new Date("2026-01-01T00:00:00Z");
        fs.writeFileSync(filename, "Alpha:0");
        fs.utimesSync(filename, timestamp, timestamp);
        // Only the archive decoder is stubbed: enumeration, stat, and replacement see real files.
        const parse = vi.fn(async (archive: string) => fs.readFileSync(archive, "utf8").split(":")[0]);
        class FixtureMapProvider extends MapProvider {
            protected override getMapNameFromFile(archive: string) {
                return parse(archive);
            }
        }

        const provider = new FixtureMapProvider();
        const added = vi.fn();
        const deleted = vi.fn();
        provider.onMapAdded.add(added);
        provider.onMapDeleted.add(deleted);
        await provider.syncMaps();
        await provider.syncMaps();
        expect(parse).toHaveBeenCalledTimes(1);
        expect(provider.isVersionInstalled("Alpha")).toBe(true);
        expect(added).toHaveBeenCalledExactlyOnceWith("Alpha");
        expect(fixture.checksum).toHaveBeenCalledExactlyOnceWith("fixture", "Alpha");

        const temporary = path.join(fixture.directory, "replacement.tmp");
        fs.writeFileSync(temporary, name + ":1");
        fs.utimesSync(temporary, timestamp, timestamp);
        const previousStat = fs.statSync(filename);
        fs.renameSync(temporary, filename);
        const currentStat = fs.statSync(filename);
        expect(currentStat.size).toBe(previousStat.size);
        expect(currentStat.mtimeMs).toBe(previousStat.mtimeMs);
        await provider.syncMaps();
        await provider.syncMaps();

        expect(parse).toHaveBeenCalledTimes(2);
        expect(provider.isVersionInstalled(name)).toBe(true);
        expect(provider.mapNameFileNameLookup[name]).toBe("test.sd7");
        expect(fixture.checksum).toHaveBeenCalledTimes(2);
        expect(fixture.checksum).toHaveBeenLastCalledWith("fixture", name);
        expect(provider.isVersionInstalled("Alpha")).toBe(name === "Alpha");
        if (name === "Alpha") {
            expect(added).toHaveBeenCalledTimes(1);
            expect(deleted).not.toHaveBeenCalled();
        } else {
            expect(added).toHaveBeenLastCalledWith("Delta");
            expect(deleted).toHaveBeenCalledExactlyOnceWith("Alpha");
        }
    });
});
