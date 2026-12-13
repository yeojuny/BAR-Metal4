// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import { beforeEach, describe, expect, it, vi } from "vitest";
import { assertFreeSpace } from "@main/utils/disk-space";
import { InsufficientSpaceError, insufficientSpaceOf } from "@shared/disk-space";

const { statfs, warn } = vi.hoisted(() => ({ statfs: vi.fn(), warn: vi.fn() }));
vi.mock("fs", () => ({ default: { promises: { statfs } } }));
vi.mock("@main/utils/logger", () => ({ logger: () => ({ warn }) }));
const FLOOR = 2 * 1024 ** 3;
const ASSETS = "/assets";
const err = (code: string) => Object.assign(new Error(code), { code });

describe("download space preflight", () => {
    beforeEach(() => {
        statfs.mockReset();
        warn.mockReset();
    });

    it.each([FLOOR, FLOOR + 4096])("accepts %i usable bytes", async (free) => {
        statfs.mockResolvedValue({ bsize: 4096, bavail: free / 4096 });
        await expect(assertFreeSpace(ASSETS, FLOOR)).resolves.toBeUndefined();
        expect(warn).not.toHaveBeenCalled();
    });

    it("refuses below the floor based on user-available blocks, not reserved blocks", async () => {
        statfs.mockResolvedValue({ bsize: 4096, bavail: 1, bfree: FLOOR / 4096 });
        await expect(assertFreeSpace(ASSETS, FLOOR)).rejects.toMatchObject({
            name: "InsufficientSpaceError",
            shortfall: { path: ASSETS, freeBytes: 4096, neededBytes: FLOOR },
        });
    });

    it("uses the nearest existing parent for a new directory, but reports the requested write path", async () => {
        statfs.mockRejectedValueOnce(err("ENOENT")).mockRejectedValueOnce(err("ENOENT")).mockResolvedValueOnce({ bsize: 4096, bavail: 0 });
        await expect(assertFreeSpace("/assets/new/nested", FLOOR)).rejects.toMatchObject({ shortfall: { path: "/assets/new/nested", freeBytes: 0, neededBytes: FLOOR } });
        expect(statfs.mock.calls).toEqual([["/assets/new/nested"], ["/assets/new"], ["/assets"]]);
    });

    it.each(["EACCES", "ENOSYS", "ENOTDIR"])("does not infer the disk is full or try a different path on %s", async (code) => {
        statfs.mockRejectedValue(err(code));
        await expect(assertFreeSpace(ASSETS, FLOOR)).resolves.toBeUndefined();
        expect(statfs).toHaveBeenCalledExactlyOnceWith(ASSETS);
        expect(warn).toHaveBeenCalledTimes(1);
    });

    it.skipIf(process.platform !== "darwin")("does not probe the system disk for an unavailable external mount", async () => {
        statfs.mockRejectedValue(err("ENOENT"));
        await expect(assertFreeSpace("/Volumes/MissingDisk/BarAssets", FLOOR)).resolves.toBeUndefined();
        expect(statfs.mock.calls).toEqual([["/Volumes/MissingDisk/BarAssets"], ["/Volumes/MissingDisk"]]);
        expect(warn).toHaveBeenCalledTimes(1);
    });

    it("recovers exact figures after Electron-style error serialization", () => {
        const shortfall = { path: '/Volumes/A "quote" [BAR_DISK_SPACE]/한국어', freeBytes: 4096, neededBytes: FLOOR };
        const source = new InsufficientSpaceError(shortfall);
        const serialized = new Error(`Error invoking remote method 'content:ensure': ${source.name}: ${source.message}`);
        expect(insufficientSpaceOf(serialized)).toEqual(shortfall);
        expect(insufficientSpaceOf(new Error("Map download failed."))).toBeUndefined();
    });
});
