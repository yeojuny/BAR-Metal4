// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { SCENARIO_IMAGE_PATH } from "@main/config/app";
import { getGameFiles } from "@main/content/game/game-files";
import { Scenario } from "@main/content/game/scenario";
import { logger } from "@main/utils/logger";
import { parseLuaTable } from "@main/utils/parse-lua-table";
import * as fs from "fs";
import * as path from "path";
import util from "util";
import zlib from "zlib";

const log = logger("game-scenarios.ts");
const gunzip = util.promisify(zlib.gunzip);

// Preview images are optional. An unreadable image or unwritable cache must never hide a playable scenario.
async function cacheScenarioImages(packageMd5: string): Promise<Set<string>> {
    const cached = new Set<string>();
    try {
        const images = await getGameFiles(packageMd5, "singleplayer/scenarios/*.{jpg,png}", false);
        if (!images.length) return cached;
        await fs.promises.mkdir(SCENARIO_IMAGE_PATH, { recursive: true });
        for (const image of images) {
            const name = path.basename(image.fileName);
            try {
                const data = await fs.promises.readFile(image.archivePath);
                const bytes = image.archivePath.endsWith(".gz") ? await gunzip(data) : data;
                await fs.promises.writeFile(path.join(SCENARIO_IMAGE_PATH, name), bytes);
                cached.add(name);
            } catch (err) {
                log.warn(`Skipping scenario preview ${name}: ${err}`);
            }
        }
    } catch (err) {
        log.warn(`Scenario previews unavailable: ${err}`);
    }
    return cached;
}

export async function getScenarios(packageMd5: string): Promise<Scenario[]> {
    try {
        const cachedImages = await cacheScenarioImages(packageMd5);
        const scenarioDefinitions = (await getGameFiles(packageMd5, "singleplayer/scenarios/*.lua", true)).filter(({ fileName }) => /[^/]*scenario[^/]*$/.test(fileName));
        const scenarios: Scenario[] = [];
        for (const scenarioDefinition of scenarioDefinitions) {
            try {
                const scenario = parseLuaTable(scenarioDefinition.data) as Scenario;
                scenario.imagepath = cachedImages.has(scenario.imagepath)
                    ? path.join(SCENARIO_IMAGE_PATH, scenario.imagepath).replaceAll("\\", "/")
                    : "";
                scenario.summary = scenario.summary.replace(/\[|\]/g, "");
                scenario.briefing = scenario.briefing.replace(/\[|\]/g, "");
                scenario.allowedsides = Array.isArray(scenario.allowedsides) && scenario.allowedsides[0] !== "" ? scenario.allowedsides : ["Armada", "Cortex", "Random"];
                scenario.startscript = scenario.startscript.slice(1, -1);
                scenarios.push(scenario);
            } catch (err) {
                console.error(`error parsing scenario lua file: ${scenarioDefinition.fileName}`, err);
            }
        }
        scenarios.sort((a, b) => a.index - b.index);
        return scenarios;
    } catch (err) {
        log.error(`Error getting scenarios: ${err}`);
        return [];
    }
}
