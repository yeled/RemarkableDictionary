#!/usr/bin/env python3
"""Build the offline dictionary that 3.29.1.0/dictionaryEnglish.qmd reads.

    python3 -I tools/build_offline_dictionary.py OUT_DIR \\
        kaikki.org-dictionary-English.jsonl.gz kaikki.org-dictionary-French.jsonl.gz

The inputs are kaikki.org's extracts of English Wiktionary, one per language
(https://kaikki.org/dictionary/English/ and .../French/, the .jsonl.gz
"all word senses" downloads). Give English first: a word's English entries
are shown before its French ones.

OUT_DIR gets SHARDS small QML files named 0000.qml to 1fff.qml. Each is a
QtObject whose property d maps a word, exactly as Wiktionary spells it, to
its entries: [language code, part of speech, first meaning], one per
Wiktionary entry. A word lives in the shard named by the FNV-1a hash of its
lower-case form (over UTF-16 code units) modulo SHARDS, in four hex digits:
the same function as shard() in the qmd, so "Pain" and "pain" share a shard.

Copy OUT_DIR to the tablet as /home/root/.local/share/remarkable-dictionary/.
The data is Wiktionary's, under CC BY-SA 4.0 and the GFDL.
"""
import gzip
import json
import os
import sys

SHARDS = 8192
MAX_ENTRIES = 4      # per word and language
MAX_GLOSS = 160      # characters

POS = {
    "adj": "adjective", "adv": "adverb", "name": "proper noun",
    "intj": "interjection", "prep": "preposition", "pron": "pronoun",
    "prep_phrase": "prepositional phrase", "num": "numeral",
    "conj": "conjunction", "det": "determiner", "punct": "punctuation",
    "postp": "postposition", "abbrev": "abbreviation",
}
GENDER = {"masculine": "m", "feminine": "f"}


def shard(key):
    """FNV-1a, 32 bit, over the UTF-16 code units of key (as JavaScript sees it)."""
    h = 0x811C9DC5
    units = key.encode("utf-16-le")
    for i in range(0, len(units), 2):
        h ^= units[i] | units[i + 1] << 8
        h = (h * 0x01000193) & 0xFFFFFFFF
    return "%04x" % (h % SHARDS)


def cut(text, n=MAX_GLOSS):
    text = " ".join(text.split())
    if len(text) <= n:
        return text
    return text[:n].rsplit(" ", 1)[0] + "…"


def entry(d):
    """[language code, part of speech, first meaning] for one Wiktionary entry, or None."""
    for sense in d.get("senses", []):
        glosses = [g for g in sense.get("glosses", []) if g and g.strip()]
        if not glosses:
            continue
        pos = POS.get(d.get("pos", ""), d.get("pos", "").replace("_", " "))
        if d.get("lang_code") == "fr" and d.get("pos") == "noun":
            genders = [GENDER[t] for t in sense.get("tags", []) if t in GENDER]
            if genders:
                pos += ", " + "/".join(dict.fromkeys(genders))
        return [d["lang_code"], pos, cut(glosses[0])]
    return None


def main(out_dir, *inputs):
    words = {}
    for path in inputs:
        with gzip.open(path, "rt", encoding="utf-8") as f:
            for line in f:
                d = json.loads(line)
                word = d.get("word")
                if not word or word == "__proto__" or d.get("lang_code") not in ("en", "fr"):
                    continue
                e = entry(d)
                if not e:
                    continue
                rows = words.setdefault(word, [])
                if sum(1 for r in rows if r[0] == e[0]) < MAX_ENTRIES and e not in rows:
                    rows.append(e)
    shards = {}
    for word, rows in words.items():
        shards.setdefault(shard(word.lower()), {})[word] = rows
    os.makedirs(out_dir, exist_ok=True)
    total = 0
    for name in ("%04x" % i for i in range(SHARDS)):
        body = json.dumps(shards.get(name, {}), ensure_ascii=False, separators=(",", ":"))
        text = "import QtQml\nQtObject { property var d: (" + body + ") }\n"
        with open(os.path.join(out_dir, name + ".qml"), "w", encoding="utf-8") as f:
            f.write(text)
        total += len(text.encode("utf-8"))
    sizes = sorted(len(s) for s in shards.values())
    print(f"{len(words)} words in {SHARDS} shards, {total / 1e6:.0f} MB; "
          f"words per shard median {sizes[len(sizes) // 2]}, max {sizes[-1]}")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
