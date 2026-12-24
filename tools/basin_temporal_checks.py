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
