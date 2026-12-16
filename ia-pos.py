# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = [  # pinned: newer spacy/preshed builds break the tokenizer
#   "spacy==3.8.7",
#   "thinc==8.3.6",
#   "preshed==3.0.10",
#   "cymem==2.0.11",
#   "murmurhash==1.0.13",
#   "blis==1.3.0",
#   "numpy>=2,<2.3",
#   "en_core_web_sm @ https://github.com/explosion/spacy-models/releases/download/en_core_web_sm-3.8.0/en_core_web_sm-3.8.0-py3-none-any.whl",
# ]
# ///
"""Part-of-speech tagging helper for ia-writer.el.

Protocol (one JSON object per line):
  stdout on startup:  {"ready": true}
  stdin:              {"id": 1, "text": "The quick fox jumps."}
  stdout:             {"id": 1, "tags": [[4, 9, "adj"], [10, 13, "noun"], ...]}
Offsets are code-point indices into TEXT (same as Emacs character offsets).
"""
import json
import sys

CLASSES = {
    "ADJ": "adj",
    "NOUN": "noun",
    "PROPN": "noun",
    "ADV": "adv",
    "VERB": "verb",
    "AUX": "verb",
    "CCONJ": "conj",
    "SCONJ": "conj",
}


def main() -> None:
    import spacy

    nlp = spacy.load("en_core_web_sm", exclude=["parser", "ner", "lemmatizer"])
    out = sys.stdout
    out.write('{"ready": true}\n')
    out.flush()
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        rid = None
        try:
            req = json.loads(line)
            rid = req.get("id")
            doc = nlp(req.get("text", ""))
            tags = [
                [t.idx, t.idx + len(t.text), CLASSES[t.pos_]]
                for t in doc
                if t.pos_ in CLASSES and any(c.isalpha() for c in t.text)
            ]
            out.write(json.dumps({"id": rid, "tags": tags}) + "\n")
        except Exception as e:  # never crash the pipe
            out.write(json.dumps({"id": rid, "error": str(e)}) + "\n")
        out.flush()


if __name__ == "__main__":
    main()
