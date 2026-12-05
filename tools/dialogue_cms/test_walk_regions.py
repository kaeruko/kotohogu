import copy
import unittest
import walk_regions

class WalkRegionTest(unittest.TestCase):
    def test_generated_matches(self):
        doc = walk_regions.load()
        self.assertEqual(walk_regions.DART.read_text(encoding='utf-8'),
                         walk_regions.generated(doc))

    def test_rejects_concave_or_empty(self):
        doc = walk_regions.load()
        for poly in ([], [[[.2,.2],[.5,.2],[.3,.3],[.5,.5],[.2,.5]]]):
            candidate = copy.deepcopy(doc)
            candidate['areas']['shopping'] = poly
            with self.assertRaises(ValueError):
                walk_regions.validate(candidate)
