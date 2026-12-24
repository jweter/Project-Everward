"""Screen-space diagnostics for basin_bench CAPTURE prefixes (requires Pillow).

Motion and disocclusion can also cause reversals. Inspect flagged frames;
these measurements alone cannot establish temporal stability.
"""
import argparse
import json

from PIL import Image, ImageChops, ImageStat


def measure(a, b, c):
    if not a.size == b.size == c.size:
        raise ValueError("capture dimensions differ")
    a, b, c = (frame.convert("L") for frame in (a, b, c))
    # Count middle-frame luma excursions outside the endpoint envelope.
    high = ImageChops.subtract(b, ImageChops.lighter(a, c))
    low = ImageChops.subtract(ImageChops.darker(a, c), b)
    histogram = ImageChops.add(high, low).histogram()
    return {
        "pixels": sum(histogram),
        "reversals_ge_16": sum(histogram[16:]),
        "mean_abs_luma_delta": [
            ImageStat.Stat(ImageChops.difference(x, y)).mean[0]
            for x, y in ((a, b), (b, c))
        ],
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix")
    prefix = parser.parse_args().prefix
    frames = []
    for index in range(3):
        with Image.open(f"{prefix}{index}.png") as image:
            frames.append(image.convert("L"))
    print(json.dumps(measure(*frames)))
