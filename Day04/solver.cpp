#include <cstddef>
#include <string>
#include <string_view>

// cant read files at compile time so we're just gonna include it
constexpr std::string_view input =
#include "input/input.inc"
;

// find the smallest period that doesnt contradict any known colors
consteval std::size_t minimum_period(std::string_view barcode)
{
    for (std::size_t p = 1; p <= barcode.size(); ++p) {
        bool valid = true;

        // each remainder corresponds to an instruction in the printer
        for (std::size_t r = 0; r < p && valid; ++r) {
            char color = '?';

            for (std::size_t i = r; i < barcode.size(); i += p) {
                char c = barcode[i];

                // unknown colors cant constrain anything
                if (c == '?')
                    continue;

                // two different colors want the same instruction
                if (color != '?' && color != c) {
                    valid = false;
                    break;
                }

                color = c;
            }
        }

        if (valid)
            return p;
    }

    return 0;
}

// solve every barcode
consteval std::size_t part1(std::string_view data)
{
    std::size_t total = 0;

    while (!data.empty()) {
        auto end = data.find('\n');
        auto line = data.substr(0, end);

        // windows moment
        if (!line.empty() && line.back() == '\r')
            line.remove_suffix(1);

        if (!line.empty())
            total += minimum_period(line);

        if (end == std::string_view::npos)
            break;

        data.remove_prefix(end + 1);
    }
    return total;
}

// apparently it was one giant barcode the entire time
consteval std::size_t part2(std::string_view data)
{
    std::string barcode;
    barcode.reserve(data.size());

    for (char c : data) {
        if (c != '\n' && c != '\r')
            barcode.push_back(c);
    }

    return minimum_period(barcode);
}

// deliberately never define this type
template <std::size_t Part1, std::size_t Part2>
struct answer;

// both answers in a compilation error
answer<part1(input), part2(input)> solution;