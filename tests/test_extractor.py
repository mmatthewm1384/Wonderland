import os
import sys

import pytest

# Ensure the parent directory is in sys.path to import your pipeline module
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from action_pair_extract import create_dependency_extractor, extract_action_pairs


@pytest.fixture(scope="module")
def nlp_pipeline():
    """
    Module-scoped fixture to load the spaCy pipeline once,
    saving significant initialization overhead across test runs.
    """
    return create_dependency_extractor()


def test_commit_hash_entity_extraction(nlp_pipeline):
    """Verify that the EntityRuler correctly flags commit hashes."""
    text = "Compiling commit 4a9f2bc8 during pipeline execution."
    doc = nlp_pipeline(text)

    commit_entities = [ent.text for ent in doc.ents if ent.label_ == "COMMIT_HASH"]
    assert "4a9f2bc8" in commit_entities


def test_extract_action_pairs_valid_log():
    """Verify that dependency parsing extracts correct verb-entity relationships."""
    log_snippet = (
        "Critical fault detected in module auth-service while compiling commit "
        "4a9f2bc8 during pipeline execution."
    )

    pairs = extract_action_pairs(log_snippet)

    assert len(pairs) > 0
    # Check that the verb 'compile' is correctly linked to the commit hash entity
    found_compile_action = any(p["entity"] == "4a9f2bc8" and p["verb"] == "compile" for p in pairs)
    assert found_compile_action, "Expected action pair linking commit 4a9f2bc8 to verb 'compile'"


def test_extract_action_pairs_empty_case():
    """Verify graceful handling of text streams devoid of target entities."""
    clean_text = "System nominal. All health checks passed successfully."
    pairs = extract_action_pairs(clean_text)

    assert pairs == []
