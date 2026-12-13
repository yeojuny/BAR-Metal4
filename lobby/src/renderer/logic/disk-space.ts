// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import { t } from "@renderer/i18n";
import { formatBytes, type InsufficientSpace } from "@shared/disk-space";

export function describeDiskSpace(shortfall: InsufficientSpace) {
    return t("lobby.api.content.insufficientSpace", {
        path: shortfall.path,
        free: formatBytes(shortfall.freeBytes),
        needed: formatBytes(shortfall.neededBytes),
    });
}

export function showDiskSpaceOnce(
    shortfall: InsufficientSpace,
    notifications: { alerts: readonly { text: string }[]; alert: (alert: { text: string; severity: "error" }) => void },
) {
    const text = describeDiskSpace(shortfall);
    if (!notifications.alerts.some((alert) => alert.text === text)) {
        notifications.alert({ text, severity: "error" });
    }
}
