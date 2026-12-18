/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "MacSDL3WindowGeometry.h"
#include "System/Config/ConfigHandler.h"

#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#include <SDL3/SDL.h>
#include <algorithm>
#include <charconv>
#include <climits>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <exception>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <system_error>

namespace recoil::mac {
namespace {
void Require(bool condition, const char* operation)
{
	if (!condition) throw std::runtime_error(std::string(operation) + ": " + SDL_GetError());
}

bool ScreenMatchesBounds(NSScreen* screen, const SDL_Rect& bounds)
{
	if (screen == nil || bounds.w <= 0 || bounds.h <= 0) return false;
	// Cocoa SDL uses CGDisplayBounds: NSScreen order and its bottom-left frame
	// coordinates are not SDL display IDs or desktop logical coordinates.
	NSNumber* screenNumber = [[screen deviceDescription] objectForKey:@"NSScreenNumber"];
	if (screenNumber == nil) return false;
	const CGRect nativeBounds = CGDisplayBounds([screenNumber unsignedIntValue]);
	return std::abs(nativeBounds.origin.x - bounds.x) < 0.5 &&
		std::abs(nativeBounds.origin.y - bounds.y) < 0.5 &&
		std::abs(nativeBounds.size.width - bounds.w) < 0.5 &&
		std::abs(nativeBounds.size.height - bounds.h) < 0.5;
}

int ScaleInset(int inset, int extent, int originalExtent)
{
	return int((int64_t(inset) * extent + originalExtent / 2) / originalExtent);
}

constexpr char windowPresentationProperty[] = "recoil.macos.window-presentation";

class WindowPresentation {
public:
	explicit WindowPresentation(NSWindow* window): window(window)
	{
		auto* center = NSNotificationCenter.defaultCenter;
		keyObserver = [center addObserverForName:NSWindowDidBecomeKeyNotification object:window queue:nil
			usingBlock:^(NSNotification*) { ForegroundChanged(); }];
		activeObserver = [center addObserverForName:NSApplicationDidBecomeActiveNotification object:NSApp queue:nil
			usingBlock:^(NSNotification*) { ForegroundChanged(); }];
	}

	~WindowPresentation()
	{
		auto* center = NSNotificationCenter.defaultCenter;
		[center removeObserver:keyObserver];
		[center removeObserver:activeObserver];
		if (fullscreen)
			NSApp.presentationOptions = previous;
	}

	void SetFullscreen(bool enabled, NSApplicationPresentationOptions beforeTransition)
	{
		if (enabled == fullscreen)
			return;
		fullscreen = enabled;
		if (fullscreen) {
			previous = beforeTransition;
			HideSystemChrome();
		} else {
			NSApp.presentationOptions = previous;
		}
	}

	void ForegroundChanged()
	{
		NSWindow* current = window;
		if (!NSApp.active || !current.visible || !current.keyWindow)
			return;
		if (fullscreen)
			HideSystemChrome();
		if (!announced) {
			announced = true;
			std::fputs("[NativeWindowPresentation] foreground=1\n", stdout);
			std::fflush(stdout);
		}
	}

private:
	void HideSystemChrome()
	{
		// AppKit applies these options while the game is active.
		const auto autoHide = NSApplicationPresentationAutoHideDock | NSApplicationPresentationAutoHideMenuBar |
			NSApplicationPresentationAutoHideToolbar;
		const auto options = (NSApp.presentationOptions & ~autoHide) |
			NSApplicationPresentationHideDock | NSApplicationPresentationHideMenuBar;
		if (NSApp.presentationOptions != options)
			NSApp.presentationOptions = options;
	}

	__weak NSWindow* window;
	id keyObserver;
	id activeObserver;
	NSApplicationPresentationOptions previous = NSApplicationPresentationDefault;
	bool fullscreen = false;
	bool announced = false;
};

void SDLCALL DestroyWindowPresentation(void*, void* value)
{
	delete static_cast<WindowPresentation*>(value);
}

} // namespace

SDL_DisplayID RequestedLaunchDisplay()
{
	Require([NSThread isMainThread], "Native launch display requires the main thread");
	const char* requested = std::getenv("BAR_MACOS_TARGET_DISPLAY");
	if (requested == nullptr) return 0;
	std::string_view remaining(requested);
	std::array<int, 4> values{};
	for (size_t i = 0; i < values.size(); ++i) {
		const size_t end = i + 1 == values.size() ? remaining.size() : remaining.find(',');
		if (end == std::string_view::npos || end == 0) return 0;
		const auto field = remaining.substr(0, end);
		const auto parsed = std::from_chars(field.data(), field.data() + field.size(), values[i]);
		if (parsed.ec != std::errc{} || parsed.ptr != field.data() + field.size()) return 0;
		if (i + 1 != values.size()) remaining.remove_prefix(end + 1);
	}
	if (values[2] <= 0 || values[3] <= 0) return 0;
	int count = 0;
	std::unique_ptr<SDL_DisplayID, decltype(&SDL_free)> displays(SDL_GetDisplays(&count), SDL_free);
	if (displays == nullptr) return 0;
	for (int i = 0; i < count; ++i) {
		SDL_Rect bounds{};
		if (SDL_GetDisplayBounds(displays.get()[i], &bounds) && bounds.x == values[0] && bounds.y == values[1] &&
			bounds.w == values[2] && bounds.h == values[3]) return displays.get()[i];
	}
	// The display may have gone away or changed mode since launch preparation.
	// Do not guess by index or equal size; the original window/mouse choice owns fallback.
	return 0;
}

SDL_Rect DisplayGeometry::BorderlessBounds() const
{
	// The fixed MVK SDL3 policy uses the desktop work area for a borderless
	// window. Native fullscreen owns the separate display-mode/safe-area path.
	return usable;
}

DisplayGeometry QueryDisplayGeometry(SDL_Window* window, SDL_DisplayID display)
{
	Require([NSThread isMainThread], "Native display geometry requires the main thread");
	if (display == 0 && window != nullptr) display = SDL_GetDisplayForWindow(window);
	if (display == 0 && window == nullptr) display = RequestedLaunchDisplay();
	if (display == 0) {
		float x = 0, y = 0;
		SDL_GetGlobalMouseState(&x, &y);
		const SDL_Point mouse{int(std::lround(x)), int(std::lround(y))};
		display = SDL_GetDisplayForPoint(&mouse);
	}
	DisplayGeometry result;
	result.id = display;
	Require(display != 0 && SDL_GetDisplayBounds(display, &result.bounds), "Cannot query logical display bounds");
	if (!SDL_GetDisplayUsableBounds(display, &result.usable) || result.usable.w <= 0 || result.usable.h <= 0)
		result.usable = result.bounds;
	result.safe = result.bounds;
	NSScreen* selected = nil;
	if (window != nullptr) {
		NSWindow* native = (__bridge NSWindow*)SDL_GetPointerProperty(SDL_GetWindowProperties(window), SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, nullptr);
		if (ScreenMatchesBounds(native.screen, result.bounds)) selected = native.screen;
	}
	if (selected == nil) {
		for (NSScreen* screen in NSScreen.screens) {
			if (ScreenMatchesBounds(screen, result.bounds)) { selected = screen; break; }
		}
	}
	if (selected == nil) return result;
	const NSEdgeInsets inset = selected.safeAreaInsets;
	const NSSize size = selected.frame.size;
	if (!std::isfinite(size.width) || !std::isfinite(size.height) || size.width <= 0 || size.height <= 0) return result;
	const auto scaleInset = [](CGFloat inset, int extent, CGFloat nativeExtent) {
		if (!std::isfinite(inset) || inset <= 0) return 0;
		return int(std::ceil(std::min<double>(inset / nativeExtent, 1.0) * extent));
	};
	const int left = scaleInset(inset.left, result.bounds.w, size.width);
	const int right = scaleInset(inset.right, result.bounds.w, size.width);
	const int top = scaleInset(inset.top, result.bounds.h, size.height);
	const int bottom = scaleInset(inset.bottom, result.bounds.h, size.height);
	if (left + right >= result.bounds.w || top + bottom >= result.bounds.h) return result;
	result.safe = {result.bounds.x + left, result.bounds.y + top, result.bounds.w - left - right, result.bounds.h - top - bottom};
	return result;
}

SDL_Rect ScaledSafeBounds(const DisplayGeometry& display, int width, int height)
{
	Require(display.bounds.w > 0 && display.bounds.h > 0 && width > 0 && height > 0, "Cannot scale empty display geometry");
	const int left = ScaleInset(display.safe.x - display.bounds.x, width, display.bounds.w);
	const int top = ScaleInset(display.safe.y - display.bounds.y, height, display.bounds.h);
	// Fullscreen mode matching scales the total inset once, as the donor does.
	const int horizontal = ScaleInset(std::max(0, display.bounds.w - display.safe.w), width, display.bounds.w);
	const int vertical = ScaleInset(std::max(0, display.bounds.h - display.safe.h), height, display.bounds.h);
	return {left, top, width - horizontal, height - vertical};
}

SDL_DisplayMode SelectFullscreenMode(const DisplayGeometry& display, int width, int height)
{
	int count = 0;
	std::unique_ptr<SDL_DisplayMode*, decltype(&SDL_free)> modes(SDL_GetFullscreenDisplayModes(display.id, &count), SDL_free);
	Require(modes != nullptr, "Cannot enumerate native fullscreen modes");
	const SDL_DisplayMode* desktop = SDL_GetDesktopDisplayMode(display.id);
	Require(desktop != nullptr, "Cannot query the native desktop mode");
	const auto retina = configHandler->GetBool("NativeAutomaticRetina");
	const float desiredDensity = retina ? 2.f : 1.f;
	const SDL_DisplayMode* selected = nullptr;
	int bestRank = -1;
	for (int i = 0; i < count; ++i) {
		const auto* mode = modes.get()[i];
		const auto safe = ScaledSafeBounds(display, mode->w, mode->h);
		const bool exact = mode->w == width && mode->h == height;
		if (!exact && (std::abs(safe.w - width) > 2 || std::abs(safe.h - height) > 2))
			continue;
		// Prefer the requested density, but retain a supported same-size mode
		// on screens whose driver does not expose the desired density.
		const int rank = (mode->pixel_density == desiredDensity ? 8 : 0) + (exact ? 4 : 0)
			+ (std::abs(mode->refresh_rate - desktop->refresh_rate) < 0.05f ? 2 : 0)
			+ (mode->format == desktop->format ? 1 : 0);
		if (rank > bestRank) { selected = mode; bestRank = rank; }
	}
	if (selected == nullptr) selected = desktop;
	return *selected;
}

SDL_Rect WindowSafeViewport(SDL_Window* window)
{
	int width = 0, height = 0, x = 0, y = 0;
	Require(SDL_GetWindowSize(window, &width, &height) && SDL_GetWindowPosition(window, &x, &y), "Cannot query native window content");
	SDL_Rect viewport{0, 0, width, height};
	if ((SDL_GetWindowFlags(window) & SDL_WINDOW_FULLSCREEN) == 0) return viewport;
	const auto display = QueryDisplayGeometry(window);
	const SDL_Rect content{x, y, width, height};
	SDL_Rect covered{}, safe{};
	// During a Cocoa display transition retain the whole current window until
	// it is contained by its actual display. Already-safe content is intersected
	// once, so it does not receive a second cutout inset.
	if (SDL_GetRectIntersection(&display.bounds, &content, &covered) && covered.w == width && covered.h == height &&
		SDL_GetRectIntersection(&display.safe, &content, &safe))
		return {safe.x - x, safe.y - y, safe.w, safe.h};
	return viewport;
}

std::array<int, 2> WindowBackingSize(SDL_Window* window)
{
	NSWindow* native = (__bridge NSWindow*)SDL_GetPointerProperty(SDL_GetWindowProperties(window), SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, nullptr);
	NSView* view = native.contentView;
	if (view == nil) return {};
	const NSRect pixels = [view convertRectToBacking:view.bounds];
	if (!(pixels.size.width > 0 && pixels.size.width <= INT_MAX && pixels.size.height > 0 && pixels.size.height <= INT_MAX))
		return {};
	return {int(std::lround(pixels.size.width)), int(std::lround(pixels.size.height))};
}

std::array<int, 4> WindowBorders(SDL_Window* window)
{
	Require([NSThread isMainThread], "Native window decorations require the main thread");
	NSWindow* native = (__bridge NSWindow*)SDL_GetPointerProperty(SDL_GetWindowProperties(window), SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, nullptr);
	Require(native != nil, "Cannot query native window decorations");
	// SDL3's Cocoa driver does not implement SDL_GetWindowBordersSize. Read
	// the real frame/content difference in logical points, without backing scale.
	const NSRect frame = native.frame;
	const NSRect content = [native contentRectForFrameRect:frame];
	const auto pixels = [](CGFloat value) { return std::max(0, int(std::lround(value))); };
	return {pixels(NSMaxY(frame) - NSMaxY(content)), pixels(NSMinX(content) - NSMinX(frame)),
		pixels(NSMinY(content) - NSMinY(frame)), pixels(NSMaxX(frame) - NSMaxX(content))};
}

static void ApplyWindowGeometryImpl(SDL_Window* window, bool fullscreen, bool borderless,
	int x, int y, int width, int height, int minimumWidth, int minimumHeight)
{
	const bool wasFullscreen = (SDL_GetWindowFlags(window) & SDL_WINDOW_FULLSCREEN) != 0;
	const auto previousPresentation = NSApp.presentationOptions;
	const auto display = QueryDisplayGeometry(window);
	SDL_DisplayMode mode{};
	if (fullscreen) {
		mode = SelectFullscreenMode(display, width, height);
		x = display.bounds.x; y = display.bounds.y;
		width = mode.w; height = mode.h;
	}
	// The caller already selected the borderless work area and bounded the
	// requested windowed frame against the original all-display desktop union.
	// Complete departure before changing the windowed frame/style. Otherwise
	// Cocoa's asynchronous transition can overwrite the requested small size.
	if (!fullscreen && wasFullscreen) {
		Require(SDL_SetWindowFullscreen(window, false) && SDL_SyncWindow(window), "Cannot leave native fullscreen");
	}
	Require(SDL_RestoreWindow(window), "Cannot restore native window");
	Require(SDL_SetWindowMinimumSize(window, minimumWidth, minimumHeight), "Cannot set native minimum window size");
	if (!fullscreen) {
		Require(SDL_SetWindowBordered(window, !borderless), "Cannot set native window border");
		// Finish style changes before placing the content. Cocoa can adjust the
		// frame while changing resizability, including a one-point edge shift.
		Require(SDL_SetWindowResizable(window, !borderless), "Cannot set native window resizability");
	}
	// Size first: Cocoa's frame/content conversion during a border-style change
	// can move the origin. Place the final content extent after that conversion.
	Require(SDL_SetWindowSize(window, width, height) && SDL_SetWindowPosition(window, x, y), "Cannot set native logical window geometry");
	Require(SDL_SetWindowFullscreenMode(window, fullscreen ? &mode : nullptr), "Cannot set native fullscreen display mode");
	Require(SDL_SetWindowFullscreen(window, fullscreen) && SDL_SyncWindow(window), "Cannot complete native fullscreen state");
	if (fullscreen) {
		const auto* actual = SDL_GetCurrentDisplayMode(display.id);
		const auto pixels = WindowBackingSize(window);
		if (actual != nullptr)
			std::fprintf(stderr, "[BARFullscreen] display=%u mode=%dx%d density=%.2f refresh=%.3f backing=%dx%d\n",
				unsigned(display.id), actual->w, actual->h, double(actual->pixel_density),
				double(actual->refresh_rate), pixels[0], pixels[1]);
	}
	const auto properties = SDL_GetWindowProperties(window);
	auto* presentation = static_cast<WindowPresentation*>(SDL_GetPointerProperty(properties, windowPresentationProperty, nullptr));
	const bool firstPresentation = presentation == nullptr;
	if (firstPresentation) {
		// In the managed application, the lobby owns the Dock icon. Keep
		// this renderer's window activatable without adding an exec tile.
		const char* accessory = std::getenv("BAR_MACOS_GAME_ACCESSORY");
		if (accessory != nullptr && std::string_view(accessory) == "1") {
			if ([NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory]) {
				std::fputs("[NativeWindowPresentation] accessory=1\n", stdout);
			} else {
				std::fputs("[NativeWindowPresentation] accessory=0\n", stderr);
			}
			std::fflush(stdout);
		}
		auto* native = (__bridge NSWindow*)SDL_GetPointerProperty(properties, SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, nullptr);
		Require(native != nil, "Cannot query the native game window");
		presentation = new WindowPresentation(native);
		// The SDL property owns this state, including cleanup on a failed set.
		Require(SDL_SetPointerPropertyWithCleanup(properties, windowPresentationProperty,
			presentation, DestroyWindowPresentation, nullptr), "Cannot track the native game window");
	}
	presentation->SetFullscreen(fullscreen, previousPresentation);
	if (firstPresentation || (fullscreen && !wasFullscreen))
		SDL_RaiseWindow(window);
	presentation->ForegroundChanged();
}

void ApplyWindowGeometry(SDL_Window* window, bool fullscreen, bool borderless,
	int x, int y, int width, int height, int minimumWidth, int minimumHeight)
{
	ApplyWindowGeometryImpl(window, fullscreen, borderless, x, y, width, height, minimumWidth, minimumHeight);
}

} // namespace recoil::mac
