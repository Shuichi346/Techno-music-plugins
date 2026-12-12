#pragma once

#include "Engine.h"

namespace acid {

// Render into memory on a worker so the editor can atomically save a complete file.
std::vector<uint8_t> renderSong(Sequence sequence, const Sample& sample, const Values& values);

} // namespace acid
