// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import { describe, expect, it, vi } from "vitest";
import { describeDiskSpace, showDiskSpaceOnce } from "@renderer/logic/disk-space";

const { t } = vi.hoisted(() => ({
    t: vi.fn((_key: string, values: { path: string; free: string; needed: string }) => `${values.path}| ${values.free} / ${values.needed}`),
}));
vi.mock("@renderer/i18n", () => ({ t }));

describe("low-disk actionable errors", () => {
    const shortfall = { path: "/assets", freeBytes: 4096, neededBytes: 2 * 1024 ** 3 };

    it("uses the configured path, free bytes, and bytes needed", () => {
        expect(describeDiskSpace(shortfall)).toBe("/assets| 4.0 KB / 2.0 GB");
        expect(t).toHaveBeenCalledWith("lobby.api.content.insufficientSpace", { path: "/assets", free: "4.0 KB", needed: "2.0 GB" });
    });

    it("coalesces repeated notifications but allows a new notice after dismissal", () => {
        const alerts: { text: string; severity: "error" }[] = [];
        const notifications = { alerts, alert: vi.fn((alert: typeof alerts[number]) => alerts.push(alert)) };
        showDiskSpaceOnce(shortfall, notifications);
        showDiskSpaceOnce(shortfall, notifications);
        expect(notifications.alert).toHaveBeenCalledTimes(1);
        expect(alerts).toEqual([{ text: "/assets| 4.0 KB / 2.0 GB", severity: "error" }]);
        alerts.pop();
        showDiskSpaceOnce(shortfall, notifications);
        expect(notifications.alert).toHaveBeenCalledTimes(2);
    });
});
