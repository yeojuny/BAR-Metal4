/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */

#ifndef SCREENSHOT_H
#define SCREENSHOT_H

#include <string>

void TakeScreenshot(std::string type, unsigned quality);
#ifdef RECOIL_METAL4_LIVE_SCENE
void FinishMetal4Screenshots();
#endif

#endif
