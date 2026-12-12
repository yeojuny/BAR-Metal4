// SPDX-FileCopyrightText: 2025 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import axios from "axios";
import { publishContentMetadata } from "@main/content/content-write-coordinator";
import * as fs from "fs";
import { removeFromArray } from "$/jaz-ts-utils/object";
import * as path from "path";
import { promisify } from "util";
import zlib from "zlib";
import { GameAI, GameVersion } from "@main/content/game/game-version";
import { parseLuaTable } from "@main/utils/parse-lua-table";
import { parseLuaOptions } from "@main/utils/parse-lua-options";
import { logger } from "@main/utils/logger";
import assert from "assert";
import { configService } from "@main/services/config.service";
import { DownloadInfo } from "@main/content/downloads";
import { getGameFiles } from "@main/content/game/game-files";
import { LuaOptionSection } from "@main/content/game/lua-options";
import { PrDownloaderAPI } from "@main/content/pr-downloader";
import { getAssetsPath, getRapidIndexPath, getPackagePath, getPoolPath, getGamePaths, getPackageReadPaths, getRapidReadPaths } from "@main/config/app";
import { fileExists } from "@main/utils/file";
import { engineProvider } from "@main/content/engine/engine-provider";
import { calcChecksum } from "@main/utils/checksums";

const log = logger("game-provider.ts");

export class GameProvider extends PrDownloaderAPI<string, GameVersion> {
    public packageGameVersionLookup: { [md5: string]: string | undefined } = {};
    public gameVersionPackageLookup: { [gameVersion: string]: string | undefined } = {};

    public override async init() {
        await this.initLookupTables();
        await this.scanPackagesDir();
        await this.scanLocalGames();

        engineProvider.onDownloadComplete.add((downloadInfo) => {
            for (const gameVersion of this.availableVersions.keys()) {
                calcChecksum(downloadInfo.name, gameVersion);
            }
        });

        return this;
    }

    public async reinit() {
        for (const dir of [getPackagePath(), getPoolPath(), getRapidIndexPath()]) {
            await fs.promises.mkdir(dir, { recursive: true });
        }
        this.availableVersions.clear();
        this.packageGameVersionLookup = {};
        this.gameVersionPackageLookup = {};
        await this.init();
    }

    // Reading all existing game versions from rapid versions index so
    // we can easily check if a version is installed from its md5
    protected async initLookupTables() {
        // Bundled history first, mutable current tags last. An absent mutable index is valid.
        for (const root of getRapidReadPaths()) {
            const index = path.join(root, configService.getConfig().rapidHost, configService.getConfig().rapidGame, "versions.gz");
            try {
                const zipped = await fs.promises.readFile(index);
                const contents = await promisify(zlib.gunzip)(zipped);
                this.indexRapidVersions(contents.toString().trim());
            } catch (error) {
                if ((error as NodeJS.ErrnoException).code !== "ENOENT") log.warn(`Could not read Rapid index ${index}: ${String(error)}`);
            }
        }
    }

    protected indexRapidVersions(versions: string) {
        for (const line of versions.split("\n")) {
            const [tag, packageMd5, , gameVersion] = line.split(",");
            if (!tag || !packageMd5 || !gameVersion) continue;
            const priorName = this.packageGameVersionLookup[packageMd5];
            const priorPackage = this.gameVersionPackageLookup[gameVersion];
            if ((priorName && priorName !== gameVersion) || (priorPackage && priorPackage !== packageMd5)) {
                log.warn(`Ignoring contradictory immutable Rapid identity: ${gameVersion}, ${packageMd5}`);
                continue;
            }
            this.packageGameVersionLookup[packageMd5] = gameVersion;
            this.gameVersionPackageLookup[gameVersion] = packageMd5;
            this.gameVersionPackageLookup[tag] = packageMd5;
        }
    }

    protected async refreshRapidLookupTablesFromRemote() {
        // This lookup feeds Lobby's offline selector. Use the same configured
        // Rapid source as its downloader and local index, not a second channel.
        const { rapidHost: host, rapidGame: game } = configService.getConfig();
        try {
            const response = await axios({ url: `https://${host}/${game}/versions.gz`, method: "get", responseType: "arraybuffer" });
            const versionsGz = Buffer.from(response.data);
            const versions = await promisify(zlib.gunzip)(versionsGz);
            this.indexRapidVersions(versions.toString().trim());
            await publishContentMetadata(getAssetsPath(), path.join(getRapidIndexPath(), host, game, "versions.gz"), versionsGz);
        } catch (err) {
            log.warn(`Couldn't refresh configured rapid lookup tables from remote: ${err}`);
        }
    }

    public async getLatestTestVersion(): Promise<GameVersion | undefined> {
        await this.refreshRapidLookupTablesFromRemote();
        const packageMd5 = this.gameVersionPackageLookup[configService.getConfig().latestGameVersion];
        const gameVersion = packageMd5 && this.packageGameVersionLookup[packageMd5];
        return packageMd5 && gameVersion ? this.availableVersions.get(gameVersion) ?? { gameVersion, packageMd5, luaOptionSections: [], ais: [] } : undefined;
    }

    protected async scanPackagesDir() {
        const packages: string[] = [];
        for (const packagesDir of getPackageReadPaths()) {
            try { packages.push(...await fs.promises.readdir(packagesDir)); }
            catch (error) { if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error; }
        }
        // Refersh lookup tables in case new versions.gz file was downloaded.
        await this.initLookupTables();
        for (const packageFile of packages) {
            if (!packageFile.endsWith(".sdp")) {
                // skip non-sdp files
                // one case is pr-downloader interruption, which makes .sdp.incomplete files
                log.debug(`Skipping non-sdp file: ${packageFile}!`);
                continue;
            }
            const packageMd5 = packageFile.split(".")[0];
            const gameVersion = this.packageGameVersionLookup[packageMd5];
            if (!gameVersion) {
                log.warn(`Not found matching game version for ${packageFile}`);
                continue;
            }
            const { luaOptionSections, ais } = await this.parsePackageMetadata(packageMd5);
            this.availableVersions.set(gameVersion, { gameVersion, packageMd5, luaOptionSections, ais });
        }
        log.info(`Found ${this.availableVersions.size} installed game versions`);
        this.availableVersions.forEach((version) => {
            log.info(`-- ${version.gameVersion}`);
        });
    }

    // Load local/custom game files from .sdd folders in the games directory
    protected async scanLocalGames() {
        async function* findLocalGames() {
            // We apply toReversed to keep the precedence order: higher precedence visited later.
            for (const gamesDir of getGamePaths().toReversed()) {
                if (await fileExists(gamesDir)) {
                    for (const entry of await fs.promises.readdir(gamesDir, { withFileTypes: true })) {
                        if ((entry.isDirectory() || entry.isSymbolicLink()) && entry.name.endsWith(".sdd")) {
                            yield [gamesDir, entry.name] as const;
                        }
                    }
                }
            }
        }

        log.info("Scanning for local games");
        for await (const [gamesDir, gameDirName] of findLocalGames()) {
            log.info(`-- Game ${gameDirName}`);
            try {
                const modOptionsLua = await fs.promises.readFile(path.join(gamesDir, gameDirName, "modoptions.lua"));
                const luaOptionSections = parseLuaOptions(modOptionsLua);
                const aiInfoLua = await fs.promises.readFile(path.join(gamesDir, gameDirName, "luaai.lua"));
                const ais = await this.parseAis(aiInfoLua);
                const gameVersion = gameDirName;
                this.availableVersions.set(gameVersion, {
                    gameVersion,
                    packageMd5: gameDirName, // kinda hacky since this doesn't have a packageMd5
                    luaOptionSections,
                    ais,
                });
            } catch (err) {
                console.error(err);
            }
        }
    }

    // A rapid tag names whichever build it points at now, so it has to go through the index to mean
    // anything. Anything the index does not know is already a build name, or a local game.
    private resolveVersion(version: string) {
        const packageMd5 = this.gameVersionPackageLookup[version];

        return packageMd5 ? (this.packageGameVersionLookup[packageMd5] ?? version) : version;
    }

    public override isVersionInstalled(version: string) {
        const resolved = this.resolveVersion(version);

        return this.availableVersions.values().some((installedVersion) => installedVersion.gameVersion === resolved);
    }

    /**
     * Downloads the actual game files, will update to latest if no specific gameVersion is specified
     * @param gameVersion e.g. "Beyond All Reason test-16289-b154c3d"
     */
    public async downloadGames(gameVersions: string[]) {
        const wanted = gameVersions.filter((gameVersion) => !this.isVersionInstalled(gameVersion));
        if (wanted.length === 0) {
            return;
        }

        log.info(`Downloading game versions: ${wanted.join(", ")}`);
        const downloadInfo = await this.downloadContent("game", wanted);
        await this.downloadComplete(downloadInfo);
        removeFromArray(this.currentDownloads, downloadInfo);

        // One invocation covers every version it was given and can only name one of them, so each is
        // confirmed against the packages directory instead of against what the download called itself.
        const defaultEngine = engineProvider.getDefaultEngine();
        for (const requested of wanted) {
            const gameVersion = this.resolveVersion(requested);
            if (!this.availableVersions.has(gameVersion)) {
                throw new Error(`No package found for game version: ${requested}`);
            }

            log.debug(`Downloaded ${gameVersion}`);
            if (defaultEngine?.installed) {
                calcChecksum(defaultEngine.id, gameVersion);
            }
        }
    }

    public async downloadGame(gameVersion = `${configService.getConfig().rapidGame}:test`) {
        return this.downloadGames([gameVersion]);
    }

    public getVersion(gameVersion: string) {
        return this.availableVersions.values().find((version) => version.gameVersion === gameVersion);
    }

    protected async parsePackageMetadata(packageMd5: string): Promise<{ luaOptionSections: LuaOptionSection[]; ais: GameAI[] }> {
        const files = await getGameFiles(packageMd5, "{modoptions.lua,luaai.lua}", true);
        const options = files.find((file) => file.fileName === "modoptions.lua");
        const ai = files.find((file) => file.fileName === "luaai.lua");
        if (!options) throw new Error(`modoptions.lua not found in package ${packageMd5}`);
        if (!ai) throw new Error(`luaai.lua not found in package ${packageMd5}`);
        return { luaOptionSections: parseLuaOptions(options.data), ais: await this.parseAis(ai.data) };
    }

    public async uninstallVersionById(gameVersion: string | undefined) {
        if (!gameVersion) {
            throw new Error("Game Version is not specified");
        }
        const version = this.availableVersions.values().find((version) => version.gameVersion === gameVersion);
        if (version) await this.uninstallVersion(version);
    }

    public async uninstallVersion(version: GameVersion) {
        if (!version) {
            throw new Error("Game Version is not specified");
        }

        assert(!version.packageMd5.endsWith(".sdd"), "Cannot uninstall local/custom game versions");

        await this.uninstallContent(version.packageMd5);
        this.availableVersions.delete(version.gameVersion);
    }

    // The scan reads every package present, which covers whatever this download added without needing to
    // be told which versions those were.
    protected override async downloadComplete(downloadInfo: DownloadInfo) {
        await this.scanPackagesDir();
        super.downloadComplete(downloadInfo);
    }

    protected async parseAis(aiInfo: Buffer): Promise<GameAI[]> {
        const ais: GameAI[] = [];
        const aiDefinitions = parseLuaTable(aiInfo);
        for (const def of aiDefinitions) {
            ais.push({
                name: def.name,
                shortName: def.name,
                description: def.desc,
            });
        }
        return ais;
    }

    // TODO reimplement a cleanup function
    // protected async cleanupOldVersions() {
    //     const maxDays = 90;
    //     const oldestDate = new Date();
    //     oldestDate.setDate(oldestDate.getDate() - maxDays);
    //     const versionsToRemove = await cacheDb.selectFrom("gameVersion").where("lastLaunched", "<", oldestDate).select("id").execute();
    //     for (const version of versionsToRemove) {
    //         // TODO: needs https://github.com/beyond-all-reason/pr-downloader/issues/21
    //         // await this.uninstallVersion(version.id);
    //     }
    // }
}

export const gameProvider = new GameProvider();
