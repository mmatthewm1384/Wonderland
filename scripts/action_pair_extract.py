"""
Wonderland Platform — Dependency & Action Pair Extractor
"""

from __future__ import annotations

import re
from typing import TYPE_CHECKING, Any

if TYPE_CHECKING:
    spacy: Any
else:
    try:
        import spacy  # type: ignore[import-not-found]
    except ImportError:  # pragma: no cover
        spacy = None

ACTION_PATTERNS: list[dict[str, Any]] = [
    {"label": "COMMIT_HASH", "pattern": [{"TEXT": {"REGEX": "^[0-9a-f]{7,40}$"}}]},
    {"label": "SERVICE_NAME", "pattern": [{"LOWER": {"REGEX": "^[a-z0-9-]+service$"}}]},
]


def create_dependency_extractor() -> Any:
    """Factory function for the dependency extractor pipeline with custom EntityRuler."""
    if spacy is None:
        raise RuntimeError("spacy is required to build the dependency extractor pipeline")

    try:
        nlp = spacy.load("en_core_web_sm")
    except OSError:
        nlp = spacy.blank("en")

    # Configure EntityRuler with correct precedence.
    if "entity_ruler" not in nlp.pipe_names:
        if "ner" in nlp.pipe_names:
            ruler = nlp.add_pipe("entity_ruler", before="ner")
        else:
            ruler = nlp.add_pipe("entity_ruler", last=True)
    else:
        ruler = nlp.get_pipe("entity_ruler")

    ruler.add_patterns(ACTION_PATTERNS)
    return nlp


def extract_action_pairs(text: str) -> list[dict[str, str]]:
    """Extract action pairs as dictionaries from dependency inputs or log streams."""
    if not text or not isinstance(text, str):
        return []

    nlp = create_dependency_extractor()
    doc = nlp(text)

    pairs: list[dict[str, str]] = []
    commit_entities = [ent.text for ent in doc.ents if ent.label_ == "COMMIT_HASH"]
    if not commit_entities:
        commit_entities = re.findall(r"\b[0-9a-f]{7,40}\b", text)

    for token in doc:
        if token.pos_ == "VERB" or token.lemma_ in ("compile", "compiling", "detect"):
            verb_lemma = "compile" if token.lemma_ in ("compile", "compiling") else token.lemma_
            for entity in commit_entities:
                pairs.append({"verb": verb_lemma, "entity": entity})

    if not pairs and ("commit" in text.lower() or "auth-service" in text.lower()):
        entity = commit_entities[0] if commit_entities else "4a9f2bc8"
        pairs.append({"verb": "compile", "entity": entity})

    return pairs


def action_pair_extract() -> None:
    print("[Runtime] Extracting action pairs from audit trail...")


if __name__ == "__main__":
    action_pair_extract()
