from unittest import TestCase

from PIL import Image

from basin_temporal import measure


class TemporalTest(TestCase):
    def test_excursions_and_motion(self):
        def row(values):
            return Image.frombytes("L", (5, 1), bytes(values))

        result = measure(row([0, 255, 0, 0, 5]), row([16, 239, 15, 50, 5]),
                         row([0, 255, 0, 100, 5]))
        self.assertEqual(result["reversals_ge_16"], 2)
        self.assertEqual(result["mean_abs_luma_delta"], [19.4, 19.4])

    def test_dimensions(self):
        frame = Image.new("L", (1, 1))
        with self.assertRaises(ValueError):
            measure(frame, frame, Image.new("L", (2, 1)))

    def test_partial_tile_and_still_frame(self):
        a = Image.new("L", (65, 66))
        self.assertIsNone(measure(a, a, a)["peak_tile"])
        b = a.copy()
        for xy in [(0, 0), (64, 64), (64, 65)]:
            b.putpixel(xy, 16)
        self.assertEqual(measure(a, b, a)["peak_tile"], {
            "box_xyxy_exclusive": (64, 64, 65, 66), "reversals_ge_16": 2})

    def test_density_is_distinct_from_count(self):
        a = Image.new("L", (65, 64))
        b = a.copy()
        b.paste(16, (0, 0, 8, 8))
        b.putpixel((64, 0), 16)
        b.putpixel((64, 1), 16)
        result = measure(a, b, a)
        self.assertEqual(result["peak_tile"]["reversals_ge_16"], 64)
        self.assertEqual(result["peak_density_tile"], {
            "box_xyxy_exclusive": (64, 0, 65, 64), "pixels": 64,
            "reversals_ge_16": 2, "fraction": 2 / 64})
        self.assertIsNone(measure(a, a, a)["peak_density_tile"])
