// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

export type InsufficientSpace = { path: string; freeBytes: number; neededBytes: number };

export function formatBytes(bytes: number) {
    const units = ["B", "KB", "MB", "GB", "TB"];
    let value = bytes;
    let unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
        value /= 1024;
        unit++;
    }
    return `${value.toFixed(unit === 0 ? 0 : 1)} ${units[unit]}`;
}

export class InsufficientSpaceError extends Error {
    constructor(public readonly shortfall: InsufficientSpace) {
        super(`Not enough free space in ${shortfall.path}: ${formatBytes(shortfall.freeBytes)} available, ${formatBytes(shortfall.neededBytes)} needed. [BAR_DISK_SPACE]${JSON.stringify(shortfall)}`);
        this.name = "InsufficientSpaceError";
    }
}

// Electron serializes only the error message for a rejected invoke.
export function insufficientSpaceOf(error: unknown): InsufficientSpace | undefined {
    if (error instanceof InsufficientSpaceError) return error.shortfall;
    if (!(error instanceof Error)) return;
    const pieces = error.message.split("[BAR_DISK_SPACE]");
    if (pieces.length < 2) return;
    // JSON remains valid if the destination itself contains the marker.
    for (let i = 1; i < pieces.length; i++) {
        try {
            const data = JSON.parse(pieces.slice(i).join("[BAR_DISK_SPACE]"));
            if (typeof data?.path === "string" && Number.isFinite(data.freeBytes) && data.freeBytes >= 0 &&
                Number.isFinite(data.neededBytes) && data.neededBytes > data.freeBytes) return data;
        } catch {
            // Try the next marker.
        }
    }
}
