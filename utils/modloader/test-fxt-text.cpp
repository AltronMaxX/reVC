#include "../../src/text/fxt_text.h"

#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

namespace {

unsigned checks;
unsigned failures;

void Check(bool condition, const char* description)
{
    ++checks;
    if (!condition) {
        std::cerr << "FAIL: " << description << '\n';
        ++failures;
    }
}

bool Matches(const FxtText::Label* label, std::string_view ascii)
{
    if (!label || label->size != ascii.size() || label->glyphs[label->size] != 0) return false;
    for (std::size_t i = 0; i < label->size; ++i)
        if (label->glyphs[i] != static_cast<unsigned char>(ascii[i])) return false;
    return true;
}

} // namespace

int main(int argc, char** argv)
{
    using FrontendModText::Atlas;
    FxtText::Table table;
    Check(table.Overlay("# Comment\r\n\tFEA_MP3\tFresh 105 FM [MP3]  # trailer\r\n"
                        "BAD! Bad key\r\n"
                        "TOOLONGNAME Bad key length\r\n"
                        "EMPTY\t \r\n"
                        "SECOND No final newline", Atlas::Latin) == 2, "mixed FXT syntax");
    Check(Matches(table.Find("FEA_MP3"), "Fresh 105 FM [MP3]"), "literal ASCII text");
    Check(table.Find("FEA_FM9") == table.Find("FEA_MP3"), "alias car label when missing");
    Check(Matches(table.Find("SECOND"), "No final newline"), "read final unterminated line");
    Check(table.Find("MISSING") == nullptr, "missing key falls through");
    Check(table.Overlay("FEA_MP3 Paradise FM [MP3]\nFEA_FM9 Car-specific label\n",
                        Atlas::Latin) == 2, "higher priority file");
    Check(Matches(table.Find("FEA_MP3"), "Paradise FM [MP3]"), "higher priority value wins");
    Check(Matches(table.Find("FEA_FM9"), "Car-specific label"), "explicit car label wins over alias");
    Check(table.Overlay("SAFE *X ~r~ ~k~ incomplete~", Atlas::Latin) == 1, "literal control characters");
    Check(Matches(table.Find("SAFE"), "_X _r_ _k_ incomplete_"), "no embedded formatting token survives");

    Check(table.Overlay("\xEF\xBB\xBF" "LATIN Caf\xC3\xA9\n"
                        "CYR \xD0\xA4\xD0\x9C", Atlas::Russian) == 2,
          "UTF-8 BOM and Cyrillic");
    const auto* cyrillic = table.Find("CYR");
    Check(cyrillic && cyrillic->size == 2 && cyrillic->glyphs[0] == 0x8D &&
          cyrillic->glyphs[1] == 0x89, "Russian glyph slots rather than Unicode values");
    Check(table.Overlay("CYR \xD4\xCC", Atlas::Russian) == 1, "CP1251 without BOM");
    cyrillic = table.Find("CYR");
    Check(cyrillic && cyrillic->glyphs[0] == 0x8D && cyrillic->glyphs[1] == 0x89,
          "CP1251 and UTF-8 map to the same glyph");
    Check(table.Overlay("LATIN Caf\xE9", Atlas::Latin) == 1 &&
          table.Find("LATIN")->glyphs[3] == 158, "CP1252 Western accent");
    Check(table.Overlay("\xEF\xBB\xBF" "BAD \xED\xA0\x80", Atlas::Latin) == 0,
          "reject invalid UTF-8 in BOM file");
    Check(table.Overlay(std::string_view("BAD A\0B", 7), Atlas::Latin) == 0, "reject embedded NUL");
    Check(table.Overlay("BAD \x01", Atlas::Latin) == 0, "reject control bytes");
    Check(table.Overlay("SAFE " + std::string(FxtText::MaxGlyphs + 1, 'X'), Atlas::Latin) == 0 &&
          Matches(table.Find("SAFE"), "_X _r_ _k_ incomplete_"), "oversize line cannot replace valid label");
    Check(table.Overlay(std::string(FxtText::MaxFileBytes + 1, 'A'), Atlas::Latin) == 0, "file size limit");

    table.Clear();
    Check(table.Size() == 0 && !table.Find("FEA_FM9"), "language unload clears table and alias");
    std::string many;
    for (std::size_t i = 0; i <= FxtText::MaxEntries; ++i) many += "K" + std::to_string(i) + " X\n";
    Check(table.Overlay(many, Atlas::Latin) == FxtText::MaxEntries &&
          table.Size() == FxtText::MaxEntries, "bounded key count");
    Check(table.Overlay("K0 Value\n", Atlas::Latin) == 1 &&
          Matches(table.Find("K0"), "Value"), "valid key remains overridable at capacity");
    FxtText::Table highest;
    Check(highest.Overlay("K0 First\nK0 Priority\nTOP Highest", Atlas::Latin) == 3,
          "last valid duplicate within one file wins");
    highest.AddFallbacks(table);
    Check(highest.Size() == FxtText::MaxEntries &&
          Matches(highest.Find("TOP"), "Highest") &&
          Matches(highest.Find("K0"), "Priority"), "retain priority across saturated key budget");

    static constexpr std::string_view stationNames[] = {
        "Fresh 105 FM [MP3]", "Paradise FM [MP3]", "VCFL [MP3]"
    };
    for (int i = 1; i < argc; ++i) {
        const auto path = std::filesystem::u8path(argv[i]);
        std::error_code ec;
        const auto length = std::filesystem::file_size(path, ec);
        if (ec || length > FxtText::MaxFileBytes) {
            Check(false, "provided fixture is unreadable or oversized");
            continue;
        }
        std::ifstream file(path, std::ios::binary);
        const std::string bytes((std::istreambuf_iterator<char>(file)), std::istreambuf_iterator<char>());
        for (auto atlas : {Atlas::Latin, Atlas::Russian, Atlas::Ukrainian}) {
            table.Clear();
            Check(file.is_open() && !file.bad() && table.Overlay(bytes, atlas) == 1, "actual VCS FXT fixture");
            bool expected = false;
            for (const auto name : stationNames) expected |= Matches(table.Find("FEA_MP3"), name);
            Check(expected && table.Find("FEA_FM9") == table.Find("FEA_MP3"), "actual station title and alias");
        }
    }

    std::cout << checks << " FXT checks; " << failures << " failures.\n";
    return failures ? 1 : 0;
}
