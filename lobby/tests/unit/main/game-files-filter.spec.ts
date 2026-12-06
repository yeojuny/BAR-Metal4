// SPDX-License-Identifier: MIT
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { gzipSync } from "node:zlib";
import { createHash } from "node:crypto";
import { getGameFiles, parseSdpFile } from "@main/content/game/game-files";

const state = vi.hoisted(() => ({ dir: "" }));
vi.mock("@main/config/app", () => ({
    getGamePaths: () => [],
    getPackageReadPaths: () => [state.dir],
    getPoolReadPaths: () => [path.join(state.dir, "pool0"), path.join(state.dir, "pool1")],
}));

function entry(name: string, content: Buffer) {
    const md5 = createHash("md5").update(content).digest();
    const length = Buffer.alloc(4);
    length.writeUInt32BE(content.length);
    const hash = md5.toString("hex");
    return {
        bytes: Buffer.concat([Buffer.from([Buffer.byteLength(name)]), Buffer.from(name), md5, Buffer.alloc(4), length]),
        file: path.join(hash.slice(0, 2), hash.slice(2) + ".gz"),
    };
}

describe("Rapid index named lookups", () => {
    const payload = Buffer.from("return {}");
    const wanted = entry("modoptions.lua", payload);
    const other = entry("terrain.bin", Buffer.from("unused"));

    beforeEach(async () => {
        state.dir = await fs.mkdtemp(path.join(os.tmpdir(), "bar-sdp-name-"));
        const archive = path.join(state.dir, "pool1", wanted.file);
        await fs.mkdir(path.dirname(archive), { recursive: true });
        await fs.writeFile(archive, gzipSync(payload));
        await fs.writeFile(path.join(state.dir, "test.sdp"), gzipSync(Buffer.concat([other.bytes, wanted.bytes])));
    });

    afterEach(() => fs.rm(state.dir, { recursive: true, force: true }));

    it("uses the first installed matching member across roots without requiring unrelated payloads", async () => {
        const result = await getGameFiles("test", "*.lua", true);
        expect(result).toHaveLength(1);
        expect(result[0]).toMatchObject({ fileName: "modoptions.lua", archivePath: path.join(state.dir, "pool1", wanted.file), data: payload });
        await expect(getGameFiles("test", "absent.lua", true)).resolves.toEqual([]);
    });

    it("still rejects a missing selected payload and an incomplete unfiltered inventory", async () => {
        await expect(getGameFiles("test", "terrain.bin", true)).rejects.toThrow("Content member is not installed");
        await expect(parseSdpFile(path.join(state.dir, "test.sdp"))).rejects.toThrow("Content member is not installed");
    });
});
