#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <limits>

namespace OALSfx {
// The PC bank is indexed by signed 32-bit file positions in the audio backend.
// Bound allocations independently: most of the RAW is streamed, not cached.
constexpr std::uint32_t MaxSampleBytes = 2 * 1024 * 1024;
constexpr std::uint32_t MaxGeneralBankBytes = 128 * 1024 * 1024;

struct Layout {
	std::uint32_t baseOffset = 0;
	std::uint32_t pedOffset = 0;
	std::uint32_t rawSize = 0;
	std::uint32_t maxPedSample = 0;
};

inline long FileLength(std::FILE* file)
{
	if (!file || std::fseek(file, 0, SEEK_END) != 0) return -1;
	const long length = std::ftell(file);
	return std::fseek(file, 0, SEEK_SET) == 0 ? length : -1;
}

template<class Sample>
bool ReadPcmBank(std::FILE* sdt, std::FILE* raw, Sample* samples, std::size_t count,
	std::size_t firstPedSample, Layout& result)
{
	static_assert(sizeof(Sample) == 20, "Classic PC SDT record size");
	if (!samples || firstPedSample == 0 || firstPedSample >= count) return false;
	const long rawBytes = FileLength(raw);
	const long descBytes = FileLength(sdt);
	if (rawBytes <= 0 || static_cast<std::uint64_t>(rawBytes) > (std::numeric_limits<std::int32_t>::max)() ||
		descBytes < 0 || static_cast<std::uint64_t>(descBytes) / sizeof(Sample) != count ||
		descBytes % sizeof(Sample) != 0 || std::fread(samples, sizeof(Sample), count, sdt) != count)
		return false;

	Layout checked;
	checked.baseOffset = samples[0].nOffset;
	checked.pedOffset = samples[firstPedSample].nOffset;
	checked.rawSize = static_cast<std::uint32_t>(rawBytes);
	if (checked.pedOffset <= checked.baseOffset || checked.pedOffset >= checked.rawSize ||
		checked.pedOffset - checked.baseOffset > MaxGeneralBankBytes) return false;

	for (std::size_t i = 0; i < count; ++i) {
		auto& sample = samples[i];
		const bool pedestrian = i >= firstPedSample;
		const std::uint32_t limit = pedestrian ? checked.rawSize : checked.pedOffset;
		if ((sample.nOffset | sample.nSize) & 1u) return false;
		if (sample.nOffset < checked.baseOffset || sample.nOffset > limit ||
			sample.nSize > limit - sample.nOffset || sample.nSize > MaxSampleBytes)
			return false;
		if (sample.nSize && (!sample.nFrequency || sample.nFrequency > 192000)) return false;
		if (pedestrian && checked.maxPedSample < sample.nSize) checked.maxPedSample = sample.nSize;
		// A few retail/translated banks contain bogus loop metadata. Keep the
		// sample playable with its full range rather than passing invalid points.
		if (sample.nLoopStart > sample.nSize || sample.nLoopEnd < -1 ||
			(sample.nLoopEnd >= 0 && (static_cast<std::uint32_t>(sample.nLoopEnd) > sample.nSize ||
				static_cast<std::uint32_t>(sample.nLoopEnd) <= sample.nLoopStart))) {
			sample.nLoopStart = 0;
			sample.nLoopEnd = -1;
		}
	}
	result = checked;
	return true;
}
}
