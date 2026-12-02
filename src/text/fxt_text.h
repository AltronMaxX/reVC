#pragma once

#include "../core/frontend_mod_text.h"

#include <array>
#include <cstddef>
#include <cstdint>
#include <map>
#include <string>
#include <string_view>

namespace FxtText {

constexpr std::size_t MaxFileBytes = 1024 * 1024;
constexpr std::size_t MaxTotalBytes = 16 * MaxFileBytes;
constexpr std::size_t MaxEntries = 8192;
constexpr std::size_t MaxGlyphs = 95;

struct Label {
    std::array<std::uint16_t, MaxGlyphs + 1> glyphs{};
    std::size_t size = 0;
};

inline bool IsRadioLabel(std::string_view key)
{
    return key == "FEA_MP3" || key == "FEA_FM9";
}

namespace Detail {

using FrontendModText::Atlas;

inline bool ReadUtf8(std::string_view bytes, std::size_t& pos, std::uint32_t& codepoint)
{
    const unsigned lead = static_cast<unsigned char>(bytes[pos++]);
    codepoint = lead;
    if (lead < 0x80) return true;
    const unsigned count = lead >= 0xC2 && lead <= 0xDF ? 1 :
        lead >= 0xE0 && lead <= 0xEF ? 2 : lead >= 0xF0 && lead <= 0xF4 ? 3 : 0;
    if (!count || count > bytes.size() - pos) return false;
    codepoint = lead & (0x7Fu >> (count + 1));
    for (unsigned i = 0; i < count; ++i) {
        const unsigned byte = static_cast<unsigned char>(bytes[pos++]);
        if ((byte & 0xC0) != 0x80) return false;
        codepoint = (codepoint << 6) | (byte & 0x3F);
    }
    const unsigned minimum = count == 1 ? 0x80 : count == 2 ? 0x800 : 0x10000;
    return codepoint >= minimum && codepoint <= 0x10FFFF &&
        !(codepoint >= 0xD800 && codepoint <= 0xDFFF);
}

inline std::uint32_t LegacyCodepoint(unsigned byte, Atlas atlas)
{
    // Both Windows code pages are ASCII-compatible. Cyrillic mod text often
    // predates widespread UTF-8 use; cover the letters these atlases display.
    if (byte < 0x80) return byte;
    if (atlas != Atlas::Latin) {
        if (byte >= 0xC0) return 0x0410 + byte - 0xC0;
        switch (byte) {
        case 0xA8: return 0x0401;
        case 0xB8: return 0x0451;
        case 0xAA: return 0x0404;
        case 0xBA: return 0x0454;
        case 0xB2: return 0x0406;
        case 0xB3: return 0x0456;
        case 0xAF: return 0x0407;
        case 0xBF: return 0x0457;
        default: break;
        }
    }
    switch (byte) {
    case 0x91: case 0x92: return '\'';
    case 0x93: case 0x94: return '"';
    case 0x96: case 0x97: return '-';
    default: return byte >= 0xA0 ? byte : '?';
    }
}

inline std::uint16_t LabelGlyph(std::uint32_t cp, Atlas atlas)
{
    if (cp == 0x00A0 || cp == '\t') return ' ';
    if (cp == 0x2018 || cp == 0x2019) return '\'';
    if (cp == 0x201C || cp == 0x201D) return '"';
    if (cp == 0x2013 || cp == 0x2014) return '-';
    if (atlas == Atlas::Latin) {
        // Reverse the game's CP1252 conversion in Text.cpp.
        if (cp >= 192 && cp <= 195) return static_cast<std::uint16_t>(cp - 64);
        if (cp >= 198 && cp <= 207) return static_cast<std::uint16_t>(cp - 66);
        if (cp >= 210 && cp <= 213) return static_cast<std::uint16_t>(cp - 68);
        if (cp >= 217 && cp <= 220) return static_cast<std::uint16_t>(cp - 71);
        if (cp >= 223 && cp <= 227) return static_cast<std::uint16_t>(cp - 73);
        if (cp >= 230 && cp <= 239) return static_cast<std::uint16_t>(cp - 75);
        if (cp >= 242 && cp <= 245) return static_cast<std::uint16_t>(cp - 77);
        if (cp >= 249 && cp <= 255) return static_cast<std::uint16_t>(cp - 80);
        if (cp == 209) return 205;
        if (cp == 241) return 206;
        if (cp == 191) return 207;
    }
    return FrontendModText::Glyph(cp, atlas);
}

inline bool Encode(std::string_view value, Atlas atlas, bool utf8, Label& label)
{
    label = {};
    for (std::size_t pos = 0; pos < value.size();) {
        std::uint32_t cp;
        if (utf8) {
            if (!ReadUtf8(value, pos, cp)) return false;
        } else {
            cp = LegacyCodepoint(static_cast<unsigned char>(value[pos++]), atlas);
        }
        if ((cp < 0x20 && cp != '\t') || cp == 0x7F || label.size >= MaxGlyphs) return false;
        // Only literal text: CFont's '~' commands alter layout and can scan
        // past the terminator if unmatched. Leading '*' hides the string.
        const auto glyph = LabelGlyph(cp, atlas);
        label.glyphs[label.size] = label.size == 0 && glyph == '*' ? '_' : glyph;
        ++label.size;
    }
    return label.size != 0;
}

inline bool Space(char ch)
{
    return ch == ' ' || ch == '\t';
}

inline void Trim(std::string_view& text)
{
    while (!text.empty() && Space(text.front())) text.remove_prefix(1);
    while (!text.empty() && Space(text.back())) text.remove_suffix(1);
}

inline bool ValidKey(std::string_view key)
{
    if (key.empty() || key.size() > 7) return false;
    for (char ch : key)
        if (!(ch >= 'A' && ch <= 'Z') && !(ch >= 'a' && ch <= 'z') &&
            !(ch >= '0' && ch <= '9') && ch != '_') return false;
    return true;
}

} // namespace Detail

class Table {
    std::map<std::string, Label, std::less<>> entries_;

public:
    void Clear() { entries_.clear(); }
    std::size_t Size() const { return entries_.size(); }

    // Overlay files in ascending priority; the later valid value wins.
    // A BOM forces UTF-8. Without one, detect UTF-8 first, then use the
    // current language's legacy Windows code page on a malformed stream.
    std::size_t Overlay(std::string_view bytes, FrontendModText::Atlas atlas)
    {
        if (bytes.size() > MaxFileBytes || bytes.find('\0') != std::string_view::npos) return 0;
        const bool bom = bytes.substr(0, 3) == "\xEF\xBB\xBF";
        if (bom) bytes.remove_prefix(3);
        bool utf8 = true;
        for (std::size_t i = 0; i < bytes.size();) {
            std::uint32_t cp;
            if (!Detail::ReadUtf8(bytes, i, cp)) {
                if (bom) return 0;
                utf8 = false;
                break;
            }
        }
        std::size_t accepted = 0;
        while (!bytes.empty()) {
            const auto eol = bytes.find_first_of("\r\n");
            auto line = bytes.substr(0, eol);
            bytes.remove_prefix(eol == std::string_view::npos ? bytes.size() : eol + 1);
            line = line.substr(0, line.find('#'));
            Detail::Trim(line);
            const auto separator = line.find_first_of(" \t");
            if (separator == std::string_view::npos) continue;
            const auto key = line.substr(0, separator);
            if (!Detail::ValidKey(key)) continue;
            auto value = line.substr(separator + 1);
            Detail::Trim(value);
            Label label;
            if (!Detail::Encode(value, atlas, utf8, label)) continue;
            const auto existing = entries_.find(key);
            if (existing != entries_.end()) existing->second = label;
            else if (entries_.size() < MaxEntries) entries_.emplace(std::string(key), label);
            else continue;
            ++accepted;
        }
        return accepted;
    }

    // Load higher-priority tables first so the global key limit cannot
    // hide an override behind thousands of lower-priority keys.
    void AddFallbacks(Table& lower)
    {
        for (auto next = lower.entries_.begin(); next != lower.entries_.end() && entries_.size() < MaxEntries;)
            entries_.insert(lower.entries_.extract(next++));
    }

    Label* Find(std::string_view key)
    {
        auto entry = entries_.find(key);
        // The dashboard (FEA_FM9) and the Sound menu (FEA_MP3) use
        // different GXT keys. Existing VCS packs supply only the latter.
        if (entry == entries_.end() && key == "FEA_FM9") entry = entries_.find("FEA_MP3");
        return entry != entries_.end() ? &entry->second : nullptr;
    }
};

} // namespace FxtText
