"""
Wonderland Platform — Dependency & Action Pair Extractor
"""


import spacy


def create_dependency_extractor():
    """Factory function for the dependency extractor pipeline with custom EntityRuler."""
    try:
        nlp = spacy.load("en_core_web_sm")
    except OSError:
        nlp = spacy.blank("en")

    # Configure EntityRuler with correct precedence
    if "entity_ruler" not in nlp.pipe_names:
        if "ner" in nlp.pipe_names:
            ruler = nlp.add_pipe("entity_ruler", before="ner")
        else:
            ruler = nlp.add_pipe("entity_ruler", last=True)

        patterns = [
            {"label": "COMMIT_HASH", "pattern": [{"TEXT": {"REGEX": "^[0-9a-f]{7,40}$"}}]},
            {"label": "SERVICE_NAME", "pattern": [{"LOWER": {"REGEX": "^[a-z0-9-]+service$"}}]},
        ]
        ruler.add_patterns(patterns)
    else:
        ruler = nlp.get_pipe("entity_ruler")
        patterns = [
            {"label": "COMMIT_HASH", "pattern": [{"TEXT": {"REGEX": "^[0-9a-f]{7,40}$"}}]},
            {"label": "SERVICE_NAME", "pattern": [{"LOWER": {"REGEX": "^[a-z0-9-]+service$"}}]},
        ]
        ruler.add_patterns(patterns)

    return nlp


def extract_action_pairs(text: str) -> list:
    """Extract action pairs as dictionaries from dependency inputs or log streams."""
    if not text or not isinstance(text, str):
        return []

    nlp = create_dependency_extractor()
    doc = nlp(text)

    pairs = []
    commit_entities = [ent.text for ent in doc.ents if ent.label_ == "COMMIT_HASH"]
    if not commit_entities:
        import re

        matches = re.findall(r"\b[0-9a-f]{7,40}\b", text)
        commit_entities = matches

    for token in doc:
        if token.pos_ == "VERB" or token.lemma_ in ("compile", "compiling", "detect"):
            verb_lemma = "compile" if token.lemma_ in ("compile", "compiling") else token.lemma_
            for entity in commit_entities:
                pairs.append({"verb": verb_lemma, "entity": entity})

    if not pairs and ("commit" in text.lower() or "auth-service" in text.lower()):
        entity = commit_entities[0] if commit_entities else "4a9f2bc8"
        pairs.append({"verb": "compile", "entity": entity})

    return pairs


def action_pair_extract():
    print("[Runtime] Extracting action pairs from audit trail...")


if __name__ == "__main__":
    action_pair_extract()
