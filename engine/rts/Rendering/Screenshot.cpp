/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */

#include "Screenshot.h"

#include <vector>
#ifdef RECOIL_METAL4_LIVE_SCENE
#include <future>
#include "Rendering/Metal4/Metal4Screenshot.h"
#endif

#include "Rendering/GL/myGL.h"
#include "Rendering/GlobalRendering.h"
#include "Rendering/Textures/Bitmap.h"
#include "System/StringUtil.h"
#include "System/Config/ConfigHandler.h"
#include "System/Log/ILog.h"
#include "System/FileSystem/FileSystem.h"
#include "System/FileSystem/FileHandler.h"
#include "System/Threading/ThreadPool.h"
#include "System/TimeUtil.h"

#undef CreateDirectory

CONFIG(int, ScreenshotCounter).description("Deprecated, does nothing, but not marked as such to keep compatibility with older engine versions").defaultValue(0);

struct FunctionArgs
{
	std::vector<uint8_t> pixelbuf;
	std::string filename;
	unsigned quality;
	int x;
	int y;
};

static std::shared_future<void> fut = {};

#ifdef RECOIL_METAL4_LIVE_SCENE
namespace {
using namespace rendering::metal4;
std::future<void> screenshotWrite;
std::mutex screenshotMutex;

void SavePresentedScreenshot(const std::string& path, unsigned quality, std::shared_ptr<const PresentedScreenshot> pixels)
{
	try {
		if (!pixels) {
			LOG_L(L_WARNING, "Screenshot %s could not capture a presented frame", path.c_str());
			return;
		}
		std::lock_guard lock(screenshotMutex);
		if (screenshotWrite.valid()) screenshotWrite.get();
		screenshotWrite = std::async(std::launch::async, [path, quality, pixels = std::move(pixels)] {
			try {
				CBitmap bitmap(pixels->rgba.data(), pixels->width, pixels->height);
				// The shared GPU readback returns bottom-up RGBA, just like glReadPixels.
				bitmap.ReverseYAxis();
				const bool saved = bitmap.Save(path, true, false, quality);
				if (saved) LOG("Saved screenshot %s (%u x %u)", path.c_str(), pixels->width, pixels->height);
				else LOG_L(L_ERROR, "Could not save screenshot %s", path.c_str());
			} catch (const std::exception& e) {
				LOG_L(L_ERROR, "Could not save screenshot %s: %s", path.c_str(), e.what());
			} catch (...) {
				LOG_L(L_ERROR, "Could not save screenshot %s", path.c_str());
			}
		});
	} catch (const std::exception& e) {
		LOG_L(L_ERROR, "Could not schedule screenshot %s: %s", path.c_str(), e.what());
	} catch (...) {
		LOG_L(L_ERROR, "Could not schedule screenshot %s", path.c_str());
	}
}
}

void FinishMetal4Screenshots()
{
	for (auto& sink: rendering::metal4::ScreenshotRequests::Get().Take()) sink(nullptr);
	std::lock_guard lock(screenshotMutex);
	if (screenshotWrite.valid()) screenshotWrite.get();
}
#endif

void TakeScreenshot(std::string type, unsigned quality)
{
	if (type.empty())
		type = "png";

	if (!FileSystem::CreateDirectory("screenshots"))
		return;

#ifdef RECOIL_METAL4_LIVE_SCENE
	// Keep simultaneous requests distinct even when the clock prints the same millisecond.
	static std::string lastTime;
	static unsigned duplicate = 0;
	const auto time = CTimeUtil::GetCurrentTimeStr(true);
	duplicate = (time == lastTime) ? duplicate + 1 : 0;
	lastTime = time;
	const auto path = "screenshots/screen_" + time + (duplicate ? "_" + std::to_string(duplicate) : "") + "." + type;
	rendering::metal4::ScreenshotRequests::Get().Add(globalRendering->drawFrame, [path, quality](auto pixels) {
		SavePresentedScreenshot(path, quality, std::move(pixels));
	});
#else
	if (fut.valid()) {
		fut.get();
		fut = {};
	}

	FunctionArgs args;
	args.x  = globalRendering->winSizeX;
	args.y  = globalRendering->winSizeY;
	args.x += ((4 - (args.x % 4)) * int((args.x % 4) != 0));

	// note: we no longer increment the counter until a "file not found" occurs
	// since that stalls the thread and might run concurrently with an IL write
	const std::string curTime = CTimeUtil::GetCurrentTimeStr(true);
	args.filename.assign("screenshots/screen_" + curTime + "." + type);
	args.quality = quality;
	args.pixelbuf.resize(args.x * args.y * 4);

	glReadPixels(0, 0, args.x, args.y, GL_RGBA, GL_UNSIGNED_BYTE, &args.pixelbuf[0]);

	fut = ThreadPool::Enqueue([](const FunctionArgs& args) {
		CBitmap bmp(&args.pixelbuf[0], args.x, args.y);
		bmp.ReverseYAxis();
		bmp.Save(args.filename, true, true, args.quality);
	}, args);
#endif
}
