from __future__ import annotations

import html
import re
import unicodedata
from collections.abc import Mapping, Sequence
from typing import Any


_DIACRITICS = re.compile(r"[\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")
_TOKEN = re.compile(r"[\u0600-\u06ff]+|[A-Za-z]+|[0-9]+")
_HTML_TAG = re.compile(r"<[^>]*>")
_SEARCH_KEYS = {
    "heading_breadcrumb", "heading", "title", "chapter_reference", "book_reference",
    "source_heading", "source_index_entry", "printed_page_number", "page_number",
    "page", "surah_number", "ayah_number", "hadith_number", "chapter_title",
    "book_title", "narrator_text", "section_title",
}

# Query-only function words. No stemming or source-text rewriting is performed.
_QUERY_STOPWORDS = {
    "ما", "ماذا", "كيف", "هل", "من", "في", "عن", "على", "الى", "إلى", "به",
    "بها", "هذا", "هذه", "ذلك", "الذي", "التي", "الذين", "الذي", "عند", "كان",
    "كانت", "يكون", "تكون", "هو", "هي", "هم", "هن", "ثم", "او", "أو", "و", "منه",
}


def normalize_search_text(value: str) -> str:
    """Create a derived Arabic-friendly search form; never use it as source text."""
    text = unicodedata.normalize("NFKC", html.unescape(value or ""))
    text = _HTML_TAG.sub(" ", text)
    # Quranic small alif is a carrier here, so preserve it as alif before mark removal.
    text = text.replace("\u0670", "ا")
    text = _DIACRITICS.sub("", text)
    text = text.translate(str.maketrans({
        "آ": "ا", "أ": "ا", "إ": "ا", "ٱ": "ا", "ى": "ي",
        "ؤ": "ء", "ئ": "ء",
        "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
        "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
        "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
        "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9",
    }))
    return re.sub(r"\s+", " ", text).strip().lower()


def tokenize(value: str, *, query: bool = False) -> list[str]:
    tokens = _TOKEN.findall(normalize_search_text(value))
    if query:
        tokens = [token for token in tokens if token not in _QUERY_STOPWORDS and (len(token) > 1 or token.isdigit())]
    return tokens


def search_terms(value: str, *, query: bool = False) -> list[str]:
    """Add conservative derived forms for common Arabic clitics and attached pronouns."""
    result: list[str] = []
    seen: set[str] = set()
    for surface in tokenize(value):
        variants = [surface]
        # Conjunction/preposition prefixes; preserve the surface form as well.
        prefixes = ("وال", "بال", "كال", "فال", "لل", "و", "ف", "ب", "ك", "ل")
        for prefix in prefixes:
            if surface.startswith(prefix) and len(surface) - len(prefix) >= 3:
                stem = surface[len(prefix):]
                variants.append(stem)
                if stem.startswith("ال") and len(stem) > 4:
                    variants.append(stem[2:])
        if surface.startswith("ال") and len(surface) > 4:
            variants.append(surface[2:])
        # Possessive/object suffixes are indexed as alternatives, never as replacements.
        for stem in tuple(variants):
            for suffix in ("هما", "كما", "كم", "كن", "هم", "هن", "ها", "ه", "نا", "ي", "ك"):
                if stem.endswith(suffix) and len(stem) - len(suffix) >= 3:
                    variants.append(stem[:-len(suffix)])
        for variant in variants:
            if query and variant in _QUERY_STOPWORDS:
                continue
            if query and len(variant) <= 1 and not variant.isdigit():
                continue
            if variant not in seen:
                seen.add(variant)
                result.append(variant)
    return result


def locator_search_text(locator: Any) -> str:
    values: list[str] = []

    def visit(node: Any) -> None:
        if isinstance(node, Mapping):
            for key, value in node.items():
                if key in _SEARCH_KEYS:
                    if isinstance(value, str):
                        values.append(value)
                    elif isinstance(value, Sequence) and not isinstance(value, (str, bytes)):
                        values.extend(str(item) for item in value if isinstance(item, (str, int, float)))
                    elif isinstance(value, Mapping):
                        visit(value)
                elif isinstance(value, Mapping):
                    visit(value)
        elif isinstance(node, Sequence) and not isinstance(node, (str, bytes)):
            for item in node:
                visit(item)

    visit(locator)
    return " ".join(values)
