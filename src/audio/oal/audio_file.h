#pragma once

#include <cstdio>
#ifdef _WIN32
#include <filesystem>
#endif

// Paths provided by the resource index are UTF-8, even when the host CRT's
// narrow-path encoding is not. Keep the existing path behavior for stock files.
inline std::FILE* OpenAudioFile(const char* path, bool utf8)
{
#ifdef _WIN32
	if (utf8) {
		try {
			return _wfopen(std::filesystem::u8path(path).c_str(), L"rb");
		} catch (const std::filesystem::filesystem_error&) {
			return nullptr;
		}
	}
#else
	(void)utf8;
#endif
	return std::fopen(path, "rb");
}
