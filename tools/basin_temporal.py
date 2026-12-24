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
    excursions = ImageChops.add(high, low)
    histogram = excursions.histogram()
    # Locate the highest-count fixed tile by count, including partial edge tiles.
    hotspot = None
    density = None
    best_rate = 0.0
    best = 0
    for y in range(0, a.height, 64):
        for x in range(0, a.width, 64):
            box = (x, y, min(x + 64, a.width), min(y + 64, a.height))
            count = sum(excursions.crop(box).histogram()[16:])
            area = (box[2] - x) * (box[3] - y)
            rate = count / area
            if rate > best_rate:
                best_rate = rate
                density = {"box_xyxy_exclusive": box, "pixels": area,
                           "reversals_ge_16": count, "fraction": rate}
            if count > best:
                best = count
                hotspot = {"box_xyxy_exclusive": box, "reversals_ge_16": count}
    return {
        "peak_tile": hotspot,
        "peak_density_tile": density,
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
