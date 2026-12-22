from __future__ import annotations

import hashlib
import unittest

from app.knowledge.ingestion.openiti_hadith_trio import BOOKS, OpenITIHadithError, parse_bytes


class OpenITIHadithTrioTests(unittest.TestCase):
    def setUp(self) -> None:
        self.book = BOOKS[2]
        self.raw = (
            "######OpenITI#\n#META# 020.BookTITLE\t:: رياض الصالحين\n#META#Header#End#\n"
            "### | [مقدمة المؤلف]\nمقدمة\nPageV01P001\n"
            "### || 1- باب الإخلاص\nمتن الباب\n"
            "### ||| 1/1-\nنص الحديث\nPageV01P002\n"
            "### ||| 2/2-\nنص ثان\n"
        ).encode("utf-8")

    def test_reconstruction_and_stable_keys(self) -> None:
        parsed = parse_bytes(self.book, self.raw, enforce_pinned_hash=False)
        self.assertEqual(b"".join(p.original_text.encode("utf-8") for p in parsed.passages), parsed.body_bytes)
        self.assertEqual(len(parsed.passages), len({p.passage_key for p in parsed.passages}))
        self.assertEqual([p.hadith_number for p in parsed.passages if p.hadith_number], ["1", "2"])
        self.assertTrue(all(p.original_text.strip() for p in parsed.passages))
        self.assertEqual(parsed.source_sha256, hashlib.sha256(self.raw).hexdigest())

    def test_rejects_non_utf8(self) -> None:
        with self.assertRaises(OpenITIHadithError):
            parse_bytes(self.book, b"#META#Header#End#\n\xff", enforce_pinned_hash=False)

    def test_rejects_wrong_pinned_digest(self) -> None:
        with self.assertRaises(OpenITIHadithError):
            parse_bytes(self.book, self.raw)


if __name__ == "__main__":
    unittest.main()
