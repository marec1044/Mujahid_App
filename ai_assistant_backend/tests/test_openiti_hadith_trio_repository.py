from __future__ import annotations

import unittest

from app.knowledge.ingestion.openiti_hadith_trio import BOOKS, ParsedBook, Passage
from app.knowledge.ingestion.openiti_hadith_trio_repository import OpenITIHadithTrioRepository


class OpenITIHadithTrioRepositoryTests(unittest.TestCase):
    def test_duplicate_source_numbers_are_preserved_but_not_written_to_unique_metadata(self) -> None:
        book = ParsedBook(
            book=BOOKS[0], raw=b"", source_sha256="0" * 64, metadata_bytes=b"", body_bytes=b"", passages=(),
        )
        passages = (
            Passage("key-1", "hadith", "first", "1" * 64, {}, "12"),
            Passage("key-2", "hadith", "second", "2" * 64, {}, "12"),
            Passage("key-3", "hadith", "third", "3" * 64, {}, "13"),
        )
        book = ParsedBook(book.book, book.raw, book.source_sha256, book.metadata_bytes, book.body_bytes, passages)
        rows = OpenITIHadithTrioRepository._hadith_metadata_rows(
            book, "edition-id", {p.passage_key: p.passage_key for p in passages}
        )
        self.assertEqual([row["hadith_number"] for row in rows], ["13"])
        self.assertEqual(len({row["hadith_number"] for row in rows}), len(rows))


if __name__ == "__main__":
    unittest.main()
