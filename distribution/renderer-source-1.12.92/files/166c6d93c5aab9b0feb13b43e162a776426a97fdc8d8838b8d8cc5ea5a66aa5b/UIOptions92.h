/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include <cstdlib>
#include <cstring>
namespace uiRelease92 {
inline bool enabled() {
 static const bool enabled = [] {
  const auto* value = std::getenv("BAR_LOCAL_UI_GENERAL92");
  return value && std::strcmp(value, "1") == 0;
 }();
 return enabled;
}
}
