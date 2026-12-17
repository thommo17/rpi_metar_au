from pathlib import Path

path = Path("library/lib/ws2811.c")
source = path.read_text()

replacements = [
    # Increase reset padding
    ("#define LED_RESET_uS                             55",
     "#define LED_RESET_uS                             300"),

    # Increase reset wait time for additional margin
    ("#define LED_RESET_WAIT_TIME                      300",
     "#define LED_RESET_WAIT_TIME                      350"),

    # Increase DMA buffer size for four slots
    ("leds * LED_COLOURS * 8 * 3",
     "leds * LED_COLOURS * 8 * 4"),

    ("(freq * 3)",
     "(freq * 4)"),

    # Normal symbols
    ("0x6  // 1 1 0",
     "0xC  // 1 1 0 0"),

    ("0x4  // 1 0 0",
     "0x8  // 1 0 0 0"),

    # Inverted symbols
    ("0x1  // 0 0 1",
     "0x3  // 0 0 1 1"),

    ("0x3  // 0 1 1",
     "0x7  // 0 1 1 1"),

    # PWM and PCM clock divisors
    ("osc_freq / (3 * freq)",
     "osc_freq / (4 * freq)"),

    # SPI clock speed
    ("ws2811->freq * 3",
     "ws2811->freq * 4"),

    # Render four slots instead of three
    ("for (l = 2; l >= 0; l--)",
     "for (l = 3; l >= 0; l--)"),

    # Update documentation
    ("3 symbols per bit + 55uS",
     "4 symbols per bit + 300uS"),
]

for old, new in replacements:
    count = source.count(old)

    if count == 0:
        raise RuntimeError(
            "Expected source not found: " + old
        )

    source = source.replace(old, new)
    print("Patched {} occurrence(s): {}".format(count, old))

path.write_text(source)

print("\nWS2812B-2020-V6 patch applied successfully.")
