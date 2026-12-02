#include "../../src/audio/oal/sfx_bank.h"

#include <array>
#include <chrono>
#include <filesystem>
#include <memory>
#include <string>
#include <vector>

namespace {
struct Sample {
	std::uint32_t nOffset, nSize, nFrequency, nLoopStart;
	std::int32_t nLoopEnd;
};

namespace fs = std::filesystem;
using File = std::unique_ptr<std::FILE, decltype(&std::fclose)>;

File Open(const fs::path& path, bool write = false)
{
#ifdef _WIN32
	std::FILE* file = nullptr;
	_wfopen_s(&file, path.c_str(), write ? L"wb+" : L"rb");
	return File(file, std::fclose);
#else
	return File(std::fopen(path.c_str(), write ? "wb+" : "rb"), std::fclose);
#endif
}

int failures = 0;
void Check(bool ok, const char* message)
{
	if (!ok) {
		std::fprintf(stderr, "FAIL: %s\n", message);
		++failures;
	}
}

void TestSynthetic()
{
	// Use a unique temp directory; tests never touch source or stock assets.
	const auto stamp = std::chrono::steady_clock::now().time_since_epoch().count();
	const auto dir = fs::temp_directory_path() / ("revc-sfx-test-" + std::to_string(stamp));
	if (!fs::create_directory(dir)) { Check(false, "temporary directory"); return; }
	const auto sdtPath = dir / "fixture.sdt";
	const auto rawPath = dir / "fixture.raw";
	{
		auto sdt = Open(sdtPath, true);
		auto raw = Open(rawPath, true);
		if (!sdt || !raw) Check(false, "temporary files");
		else {
			// A 100,000-byte ped sample must not be forced into the 79,000-byte stock slot.
			std::array<Sample, 3> samples = {{{0, 4, 22050, 0, -1}, {4, 100000, 22050, 6, 200000}, {100004, 4, 22050, 0, -1}}};
			std::array<Sample, 3> output{};
			OALSfx::Layout layout;
			Check(std::fseek(raw.get(), 100007, SEEK_SET) == 0 && std::fputc(0, raw.get()) == 0, "RAW fixture");
			auto readFixture = [&] {
				if (std::fseek(sdt.get(), 0, SEEK_SET) != 0 ||
					std::fwrite(samples.data(), sizeof(Sample), samples.size(), sdt.get()) != samples.size())
					return false;
				return OALSfx::ReadPcmBank(sdt.get(), raw.get(), output.data(), output.size(), 1, layout);
			};
			Check(readFixture(), "valid large ped sample");
			Check(layout.baseOffset == 0 && layout.pedOffset == 4 && layout.maxPedSample == 100000 && layout.rawSize == 100008,
			      "dynamic slot size and bounds");
			Check(output[1].nLoopStart == 0 && output[1].nLoopEnd == -1, "invalid loop gracefully disabled");
			samples[0].nSize = 6;
			Check(!readFixture(), "reject generic sample crossing bank boundary");
			samples[0].nSize = 4;
			samples[1].nFrequency = 0;
			Check(!readFixture(), "reject invalid sample rate");
			samples[1].nFrequency = 22050;
			samples[2].nSize = 6;
			Check(!readFixture(), "reject sample past RAW end");
			samples[2].nSize = 4;
			samples[2].nOffset = 100003;
			Check(!readFixture(), "reject unaligned PCM");
			Check(!OALSfx::ReadPcmBank(sdt.get(), raw.get(), output.data(), 2, 1, layout), "reject wrong SDT entry count");
		}
	}
	std::error_code cleanup;
	fs::remove(sdtPath, cleanup);
	fs::remove(rawPath, cleanup);
	fs::remove(dir, cleanup);
}
}

int main(int argc, char** argv)
{
	TestSynthetic();
	for (int i = 1; i < argc; ++i) {
		const fs::path audio = argv[i];
		auto sdt = Open(audio / "sfx.SDT");
		auto raw = Open(audio / "sfx.RAW");
		std::vector<Sample> samples(9941);
		OALSfx::Layout layout;
		Check(OALSfx::ReadPcmBank(sdt.get(), raw.get(), samples.data(), samples.size(), 524, layout), "real PC SFX bank");
		std::printf("SFX bank %d: %zu records, RAW %u bytes, max ped slot %u bytes\n",
		            i, samples.size(), layout.rawSize, layout.maxPedSample);
	}
	std::printf("SFX bank validation: %d failures\n", failures);
	return failures ? 1 : 0;
}
