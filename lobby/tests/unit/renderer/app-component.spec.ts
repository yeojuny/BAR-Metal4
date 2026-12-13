// SPDX-FileCopyrightText: 2025 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { describe, it, expect, vi } from "vitest";
import { shallowMount } from "@vue/test-utils";
import App from "@renderer/App.vue";

Object.defineProperty(window, "barNavigation", {
    value: {
        onNavigateTo: vi.fn(),
    },
    writable: true,
});

vi.mock("@renderer/store/settings.store", () => ({
    settingsStore: {
        isInitialized: true,
        skipIntro: true,
        devMode: false,
    },
}));

vi.mock("@renderer/store/infos.store", () => ({
    infosStore: {
        lobby: { version: "1.2.3" },
    },
}));

vi.mock("@renderer/store/battle.store", () => ({
    battleStore: {
        isLobbyOpened: false,
        isSelectingGameMode: false,
    },
}));

vi.mock("@renderer/store/me.store", () => ({
    me: { isAuthenticated: true },
    auth: { playOffline: vi.fn() },
}));

vi.mock("@renderer/store/tachyon.store", () => ({
    tachyonStore: { isConnected: true },
}));

vi.mock("@renderer/utils/play-random-music", () => ({
    playRandomMusic: vi.fn(),
}));

vi.mock("@renderer/composables/useGlobalKeybindings", () => ({
    useGlobalKeybindings: vi.fn(),
}));

// Mock direct children at the same module paths App.vue imports. Shallow mounting alone does not stop Vite from loading their dependency graphs.
vi.mock("@renderer/components/battle/StickyBattle.vue", () => ({ default: { name: "StickyBattle", template: "<div />" } }));
vi.mock("@renderer/components/misc/Background.vue", () => ({ default: { name: "Background", template: "<div />" } }));
vi.mock("@renderer/components/misc/DebugSidebar.vue", () => ({ default: { name: "DebugSidebar", template: "<div />" } }));
vi.mock("@renderer/components/misc/Error.vue", () => ({ default: { name: "Error", template: "<div />" } }));
vi.mock("@renderer/components/misc/InitialSetup.vue", () => ({ default: { name: "InitialSetup", template: "<div />" } }));
vi.mock("@renderer/components/misc/IntroVideo.vue", () => ({ default: { name: "IntroVideo", template: "<div />" } }));
vi.mock("@renderer/components/navbar/NavBar.vue", () => ({ default: { name: "NavBar", template: "<div />" } }));
vi.mock("@renderer/components/navbar/Settings.vue", () => ({ default: { name: "Settings", template: "<div />" } }));
vi.mock("@renderer/components/navbar/ServerSettings.vue", () => ({ default: { name: "ServerSettings", template: "<div />" } }));
vi.mock("@renderer/components/notifications/Notifications.vue", () => ({ default: { name: "Notifications", template: "<div />" } }));
vi.mock("@renderer/components/prompts/PromptContainer.vue", () => ({ default: { name: "PromptContainer", template: "<div />" } }));
vi.mock("@renderer/components/common/Loader.vue", () => ({ default: { name: "Loader", template: "<div />" } }));
vi.mock("@renderer/components/battle/FullscreenGameModeSelector.vue", () => ({ default: { name: "FullscreenGameModeSelector", template: "<div />" } }));

vi.mock("@renderer/components/battle/ActiveLobbyPreview.vue", () => ({ default: { name: "ActiveLobbyPreview", template: "<div />" } }));
vi.mock("@renderer/components/misc/ReconnectingOverlay.vue", () => ({ default: { name: "ReconnectingOverlay", template: "<div />" } }));
vi.mock("@renderer/components/misc/LogInConfirmationModal.vue", () => ({ default: { name: "LogInConfirmationModal", template: "<div />" } }));
vi.mock("@renderer/components/user/ReportUserModal.vue", () => ({ default: { name: "ReportUserModal", template: "<div />" } }));
vi.mock("@renderer/components/battle/RejoinBattleModal.vue", () => ({ default: { name: "RejoinBattleModal", template: "<div />" } }));
vi.mock("@renderer/components/battle/results/BattleResultsModal.vue", () => ({ default: { name: "BattleResultsModal", template: "<div />" } }));
vi.mock("@renderer/components/controls/Button.vue", () => ({ default: { name: "Button", template: "<div />" } }));

vi.mock("@renderer/store/party.store", () => ({
    partyStore: { state: "none" },
    PlayersPartyState: { None: "none" },
}));
vi.mock("@renderer/store/chat.store", () => ({ chatStore: { partyChats: new Map() } }));
vi.mock("@renderer/composables/useLogInConfirmation", () => ({
    useLogInConfirmation: () => ({ isOpen: false, intendedRoute: undefined }),
}));

// Router mock
vi.mock("vue-router", () => ({
    useRouter: () => ({
        currentRoute: { value: { meta: {} } },
        push: vi.fn(),
        beforeEach: vi.fn(),
        afterEach: vi.fn(),
    }),
}));

describe("App.vue", () => {
    it("renders the App root and lobby version", () => {
        const wrapper = shallowMount(App, {
            global: {
                stubs: ["RouterView", "Transition", "Suspense", "KeepAlive"],
            },
        });
        expect(wrapper.find("#wrapper").exists()).toBe(true);
        expect(wrapper.text()).toContain("1.2.3");
        expect(wrapper.findComponent({ name: "Error" }).exists()).toBe(true);
    });
});
