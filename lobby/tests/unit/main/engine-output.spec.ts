// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { once } from "node:events";
import { PassThrough } from "node:stream";
import { expect, it } from "vitest";
import { logEngineOutput } from "@main/game/engine-output";

it("retains whole records and reads Recoil severity on both pipes", async () => {
    const records: [string, string][] = [];
    const log = {
        info: (s: string) => records.push(["info", s]),
        warn: (s: string) => records.push(["warn", s]),
        error: (s: string) => records.push(["error", s]),
    };
    const stdout = new PassThrough();
    logEngineOutput(stdout, "stdout", log);
    const warn = "[t=00:00:16.897241][f=-000001] [Font] Warning: 글꼴";
    const buffer = Buffer.from(warn);
    stdout.write(buffer.subarray(0, buffer.length - 1));
    stdout.write(buffer.subarray(buffer.length - 1));
    const endOut = once(stdout, "end");
    stdout.end("\r\nError: missing asset\nregular text about Error: examples\n");
    await endOut;
    const stderr = new PassThrough();
    logEngineOutput(stderr, "stderr", log);
    const endErr = once(stderr, "end");
    const fatal = "\x1b[31m[Metal] Fatal: encoder failed\x1b[39m";
    stderr.end("TSM AdjustCapsLockLEDForKeyTransitionHandling\n" + fatal);
    await endErr;
    expect(records).toEqual([
        ["warn", warn],
        ["error", "Error: missing asset"],
        ["info", "regular text about Error: examples"],
        ["info", "[stderr] TSM AdjustCapsLockLEDForKeyTransitionHandling"],
        ["error", "[stderr] " + fatal],
    ]);
});
