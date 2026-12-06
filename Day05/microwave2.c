#include <stdint.h>

// rather than an actual execution this merely has to contain the theoretical ability to do stuff
// it defines all the behavioral parameters so i can throw angr at it
enum {
    NOP,
    APPEND,
    MULTIPLY,
    DIVIDE,
    REPLACE,
    OCTAL,
    BACKSPACE
};

typedef struct {
    uint64_t op;
    uint64_t a;
    uint64_t b;
} button_t;

// append a number to the display
static uint64_t append(uint64_t value, uint64_t a)
{
    uint64_t scale = 10;

    while (a >= scale)
        scale *= 10;

    return value * scale + a;
}

// replace all occurrences of a digit
static uint64_t replace(uint64_t value, uint64_t a, uint64_t b)
{
    uint64_t result = 0;
    uint64_t place = 1;

    do {
        uint64_t digit = value % 10;
        if (digit == a) digit = b;
        result += digit * place;
        place *= 10;
        value /= 10;
    } while (value);
    return result;
}

// convert to octal, then larp that the digits are decimal
static uint64_t octal(uint64_t value)
{
    uint64_t result = 0;
    uint64_t place = 1;

    while (value) {
        result += (value % 8) * place;
        place *= 10;
        value /= 8;
    }

    return result;
}

// the microwave instruction set
__attribute__((noinline))
uint64_t press(uint64_t value, uint64_t op, uint64_t a, uint64_t b)
{
    switch (op) {
        case NOP:
            return value;

        case APPEND:
            return append(value, a);

        case MULTIPLY:
            return value * a;

        case DIVIDE:
            return value / a;

        case REPLACE:
            return replace(value, a, b);

        case OCTAL:
            return octal(value);

        case BACKSPACE:
            return value / 10;

        default:
            return value;
    }
}

// dispatch without symbolic memory indexing
__attribute__((noinline))
uint64_t dispatch(uint64_t value, uint64_t index, const button_t *buttons, uint64_t count)
{
    for (uint64_t i = 0; i < count; ++i) {
        if (index == i)
            return press(value,
                         buttons[i].op,
                         buttons[i].a,
                         buttons[i].b);
    }

    return value;
}

// execute one button instead of an entire sequence
__attribute__((noinline))
uint64_t microwave(uint64_t display, const button_t *buttons, uint64_t count, uint64_t index)
{
    uint64_t result = dispatch(display, index, buttons, count);

    // apparently the microwave has safety features
    return result > 9999 ? display : result;
}

// angr my beloved solve this bitch
int main(void)
{
    return 0;
}