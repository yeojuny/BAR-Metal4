// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { createInterface } from "node:readline";
import type { Readable } from "node:stream";
import { stripVTControlCharacters } from "node:util";

type EngineLog = Record<"info" | "warn" | "error", (message: string) => void>;

// Recoil's console sink writes all levels to stdout. Its formatter puts the
// level after the optional time, frame and log section, immediately before ": ".
const recoilLevel = /^(?:\[t=[^\]]*\])?(?:\[f=[^\]]*\])?\s*(?:\[[^\]]+\]\s*)?(Warning|Deprecated|Error|Fatal): /;

export function logEngineOutput(input: Readable, stream: "stdout" | "stderr", log: EngineLog) {
    const lines = createInterface({ input, terminal: false, crlfDelay: Infinity });
    lines.on("line", (line: string) => {
        const level = recoilLevel.exec(stripVTControlCharacters(line))?.[1];
        const message = stream === "stderr" ? `[stderr] ${line}` : line;
        if (level === "Fatal" || level === "Error") log.error(message);
        else if (level === "Warning" || level === "Deprecated") log.warn(message);
        else log.info(message);
    });
}
