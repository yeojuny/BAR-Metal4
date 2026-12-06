// SPDX-License-Identifier: MIT
import path from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";
import { resolveNativeChecksumProcess } from "@main/config/native-engine-runner";
import { getNativeRuntimeForVersion } from "@main/game/packaged-runtime";

vi.mock("@main/game/packaged-runtime", () => ({ getNativeRuntimeForVersion: vi.fn() }));

describe("native checksum command preparation", () => {
    const runtime = {
        binary: "/pkg/bin/engine",
        checksumBinary: "/pkg/bin/checksum",
        root: "/pkg",
        dataDirectory: "/pkg/data",
        manifest: { engine: { lane: "development" as const } },
    } as ReturnType<typeof getNativeRuntimeForVersion>;

    afterEach(() => vi.resetAllMocks());

    it("derives the command and environment from one verified runtime, then verifies afresh on the next operation", () => {
        const get = vi.mocked(getNativeRuntimeForVersion);
        get.mockReturnValueOnce(runtime).mockImplementationOnce(() => { throw new Error("SHA-256 mismatch"); });
        const plan = resolveNativeChecksumProcess("dev", "/writable");
        expect(plan).toEqual({
            enginePath: "/pkg/bin", spawnCommand: "/pkg/bin/checksum",
            env: expect.objectContaining({ SPRING_DATADIR: [runtime.dataDirectory, "/writable"].join(path.delimiter) }),
        });
        expect(get).toHaveBeenCalledExactlyOnceWith("dev");
        expect(() => resolveNativeChecksumProcess("dev", "/writable")).toThrow("SHA-256 mismatch");
        expect(get).toHaveBeenCalledTimes(2);
    });

    it("cannot prepare a spawn when the selected lane has no checksum command", () => {
        vi.mocked(getNativeRuntimeForVersion).mockReturnValue({ ...runtime, checksumBinary: undefined });
        expect(() => resolveNativeChecksumProcess("dev", "/writable")).toThrow("no packaged checksum command");
    });
});
