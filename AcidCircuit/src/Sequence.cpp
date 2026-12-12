#include "Sequence.h"

#include <algorithm>
#include <cmath>
#include <random>

namespace acid {

int Sequence::length() const {
    int total = 0;
    for (Scene scene : scenes)
        total += scene.bars;
    return total;
}

int Sequence::sceneAt(int bar) const {
    if (bar < 0)
        return -1;
    for (int i = 0; i < slots; ++i) {
        if (bar < scenes[i].bars)
            return i;
        bar -= scenes[i].bars;
    }
    return -1;
}

bool Sequence::valid() const {
    if (selected >= banks || mode > Live)
        return false;
    for (auto scene : scenes)
        if (scene.bank >= banks || scene.bars > 16)
            return false;
    for (auto level : levels)
        if (level > 100)
            return false;
    for (auto flag : mute)
        if (flag > 1)
            return false;
    for (const auto& pattern : patterns) {
        for (int i = 0; i < steps; ++i) {
            auto note = pattern.notes[i];
            if ((note && (note < 24 || note > 72)) || pattern.slides[i] > 1 || pattern.accents[i] > 1)
                return false;
            for (const auto& row : pattern.hits)
                if (row[i] > 2)
                    return false;
        }
    }
    return true;
}

int previewBpm(const Values& values) {
    return 90 + static_cast<int>(std::round(100 * values[Tempo]));
}

void generateBass(Pattern& pattern, uint32_t seed) {
    std::minstd_rand random(seed);
    constexpr int minor[] = {33, 33, 33, 36, 38, 40, 43, 45, 45, 48, 52};
    for (int i = 0; i < steps; ++i) {
        bool rest = i != 0 && random() % 100 < 24;
        pattern.notes[i] = rest ? 0 : (i == 0 ? 33 : minor[random() % std::size(minor)]);
        pattern.accents[i] = !rest && (i == 0 || random() % 100 < 32);
    }
    for (int i = 0; i < steps; ++i)
        pattern.slides[i] = pattern.notes[i] && pattern.notes[(i + 1) % steps] && random() % 100 < 34;
}

Sequence factorySequence() {
    Sequence seq;
    // Sixteenth-note patterns in A minor. Each row is one four-beat bar.
    auto make = [&](int bank, std::array<uint8_t, steps> notes, std::string_view accents,
                    std::string_view slides, std::array<std::string_view, 9> parts) {
        auto& p = seq.patterns[bank];
        p.notes = notes;
        for (int i = 0; i < steps; ++i) {
            p.accents[i] = accents[i] == 'x';
            p.slides[i] = slides[i] == 'x';
            for (size_t line = 0; line < parts.size(); ++line) {
                auto row = parts[line];
                const int t = line == 8 ? drumCount : static_cast<int>(line);
                if (i < static_cast<int>(row.size()))
                    p.hits[t][i] = row[i] == 'X' ? 2 : row[i] == 'x' ? 1 : 0;
            }
        }
    };
    constexpr auto kick = "X...X...X...X...";
    constexpr auto clap = "....X.......X...";
    constexpr auto open = "..X...x...X...x.";
    constexpr auto hats = "x..x.x..x..x.x..";
    make(0, {33,0,45,0, 0,33,36,0, 33,0,0,40, 0,0,43,45},
         "x.....x....x....", ".....x........x.",
         {kick, "", "", "....x.......x...", "..x.......x.", "", "", "", ""});
    make(1, {33,33,45,0, 33,36,40,0, 33,0,45,40, 0,33,43,45},
         "x.x...x...x..x..", ".x...x....x...x.",
         {kick, "", clap, hats, open, "", ".......x.......x", "", ""});
    make(2, {33,33,45,0, 36,33,40,43, 33,0,45,40, 0,36,43,45},
         "x.x...x.x..x..x.", ".x..x.x...x...x.",
         {kick, "....x......xX...", clap, hats, open, ".........x.....x", "",
          ".......x........", "...x...........x"});
    make(3, {33,0,45,48, 33,0,43,40, 33,36,45,0, 40,43,40,36},
         "x..x..x...x.x..x", "..x...x..x..x.x.",
         {"X...X...X..xX...", "....X.....x.X.xx", clap, "xx.x.x..xx.x.x.x", open,
          ".......x.....x.X", "...x.....x......", "", "......x........."});
    make(4, {33,45,33,52, 48,33,45,0, 33,43,40,45, 33,0,36,40},
         "x..x..x..x.x..x.", "x..x.x..x.x...x.",
         {kick, "....x..x....X...", clap, "xx..xx.xx..xxx.x", open, "...x.....x.....x",
          ".....x.....x....", "", ".x............x."});
    make(5, {45,0,0,0, 40,0,43,45, 0,0,52,48, 0,0,36,40},
         "x......x..x....x", "......x...x...x.",
         {"", ".............xxx", "....x.......X...", ".x...x...x...x..", "", ".......x...x....",
          "...x............", "", "X.........x....."});
    make(6, {33,33,45,48, 33,40,43,45, 33,36,45,52, 33,43,40,36},
         "x.x..x.x..xx.x..", ".xx..xx..xx..x.x",
         {"X...X...X...X..x", "....X..x....X.xx", clap, "xx.x.x.xxx.xxx.x", open,
          "...x.....x...x..", ".....x.....x....", ".x.....x.......x", "......x....x...."});
    make(7, {33,0,0,0, 0,0,40,0, 33,0,0,0, 0,0,0,0},
         "x.......x.......", "................",
         {kick, "", "", "....x.......x...", "..x.......x.....", "", "", "", ""});
    // The second percussion page adds fills and syncopation in the later sections.
    seq.patterns[3].hits[9][12] = 1;
    seq.patterns[3].hits[8][14] = 1;
    seq.patterns[4].hits[12][3] = 1;
    seq.patterns[4].hits[11][6] = 1;
    seq.patterns[4].hits[10][10] = 2;
    seq.patterns[5].hits[13][9] = 1;
    seq.patterns[6].hits[15][0] = 1;
    for (int i : {1, 3, 7, 9, 11, 15})
        seq.patterns[6].hits[14][i] = 1;
    seq.scenes = {{{0,8},{1,8},{2,8},{3,4}, {2,8},{4,8},{3,4},{5,8},
                   {6,8},{4,8},{5,4},{6,8}, {3,4},{2,8},{1,8},{7,8}}};
    return seq;
}

} // namespace acid
