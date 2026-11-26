#!/usr/bin/env python3
"""Generate initial 50-skill registry v1 manifest from the canonical catalog."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

CATALOG: list[tuple[str, str, str, str]] = [
    ("01", "Architecture", "Domain I: Foundation, Architecture & Governance", "Platform architecture, system composition, structural boundaries, architectural decisions."),
    ("02", "Governance", "Domain I: Foundation, Architecture & Governance", "Authority hierarchy, governance processes, decision rights, approval rules."),
    ("03", "Documentation", "Domain I: Foundation, Architecture & Governance", "Technical documentation, information architecture, document standards, maintenance."),
    ("04", "Evidence", "Domain I: Foundation, Architecture & Governance", "Evidence collection, provenance, traceability, claim substantiation, audit records."),
    ("05", "Skill Authoring", "Domain I: Foundation, Architecture & Governance", "Skill specifications, authoring standards, capability boundaries, skill packaging."),
    ("06", "Systems Engineering", "Domain I: Foundation, Architecture & Governance", "Requirements engineering, constraints, system decomposition, trade-off analysis."),
    ("07", "Runtime & Infrastructure", "Domain I: Foundation, Architecture & Governance", "Execution substrates, infrastructure architecture, runtime environments."),
    ("08", "Memory & Data Integrity", "Domain I: Foundation, Architecture & Governance", "Durable memory, persistence, lineage, consistency, recovery of stored state."),
    ("09", "Verification & Testing", "Domain I: Foundation, Architecture & Governance", "Test strategy, test design, verification, validation, evaluation results."),
    ("10", "Operations & Recovery", "Domain I: Foundation, Architecture & Governance", "Operational procedures, incident response, continuity, restoration, runbooks."),
    ("11", "Risk & Assurance Engineering", "Domain I: Foundation, Architecture & Governance", "Risk identification, impact analysis, assurance cases, risk treatment tracking."),
    ("12", "Standards & Specification Engineering", "Domain I: Foundation, Architecture & Governance", "Technical standards, normative requirements, specification structure, conformance criteria."),
    ("13", "Knowledge Architecture", "Domain I: Foundation, Architecture & Governance", "Knowledge models, taxonomies, semantic relationships, controlled vocabularies."),
    ("14", "Security Architecture", "Domain I: Foundation, Architecture & Governance", "Security boundaries, defense-in-depth architecture, security design principles."),
    ("15", "Lifecycle & Configuration Governance", "Domain I: Foundation, Architecture & Governance", "Configuration baselines, controlled states, lifecycle definitions, configuration traceability."),
    ("16", "Observability", "Domain II: Engineering, Operations & Control", "Telemetry, diagnostics, runtime visibility, operational signals."),
    ("17", "Content Identity & Provenance", "Domain II: Engineering, Operations & Control", "Content hashes, immutable identity, source attribution, integrity verification."),
    ("18", "Change Management", "Domain II: Engineering, Operations & Control", "Change proposals, impact assessment, review coordination, change records."),
    ("19", "Resource Governance", "Domain II: Engineering, Operations & Control", "Resource budgets, allocation rules, quotas, capacity constraints."),
    ("20", "Interface Design", "Domain II: Engineering, Operations & Control", "Interface contracts, interaction behavior, API and system boundary design."),
    ("21", "Identity & Trust Management", "Domain II: Engineering, Operations & Control", "Principal identity, credential relationships, trust establishment and lifecycle."),
    ("22", "Topology & Federation", "Domain II: Engineering, Operations & Control", "Entity relationships, membership models, topology, federation structures."),
    ("23", "Policy & Authorization", "Domain II: Engineering, Operations & Control", "Policy application, access decisions, capabilities, authorization evaluation."),
    ("24", "Artifact Lifecycle & Release Control", "Domain II: Engineering, Operations & Control", "Artifact transitions, release preparation, promotion controls, rollback and retirement."),
    ("25", "Dependency & Compatibility Management", "Domain II: Engineering, Operations & Control", "Dependency relationships, version compatibility, evolution and migration analysis."),
    ("26", "Threat Modeling", "Domain III: Security, Privacy & Resilience", "Threat identification, attack-surface analysis, adversarial scenarios, mitigations."),
    ("27", "Cryptography & Key Management", "Domain III: Security, Privacy & Resilience", "Cryptographic design, key lifecycle, signing, encryption, rotation."),
    ("28", "Privacy Engineering", "Domain III: Security, Privacy & Resilience", "Data minimization, privacy boundaries, retention controls, privacy impact analysis."),
    ("29", "Secrets & Credential Operations", "Domain III: Security, Privacy & Resilience", "Secret storage, distribution, rotation, revocation, exposure response."),
    ("30", "Supply Chain Security", "Domain III: Security, Privacy & Resilience", "Component provenance, dependency integrity, build-chain security, artifact authenticity."),
    ("31", "Network & Connectivity Engineering", "Domain III: Security, Privacy & Resilience", "Network design, routing, connectivity, segmentation, transport behavior."),
    ("32", "Isolation & Containment Engineering", "Domain III: Security, Privacy & Resilience", "Veil boundaries, workload isolation, sandboxing, containment guarantees."),
    ("33", "Backup & Disaster Recovery", "Domain III: Security, Privacy & Resilience", "Backup architecture, recovery objectives, restoration strategies, disaster exercises."),
    ("34", "Reliability & Resilience Engineering", "Domain III: Security, Privacy & Resilience", "Failure models, fault tolerance, graceful degradation, resilience measurement."),
    ("35", "Incident Forensics & Response", "Domain III: Security, Privacy & Resilience", "Incident evidence preservation, investigation, containment coordination, post-incident analysis."),
    ("36", "Compute & Workload Scheduling", "Domain IV: Compute, Storage & Data Systems", "Workload placement, scheduling policies, execution priorities, compute allocation."),
    ("37", "Storage Architecture", "Domain IV: Compute, Storage & Data Systems", "Storage substrates, volume design, storage classes, durability characteristics."),
    ("38", "Data Architecture & Modeling", "Domain IV: Compute, Storage & Data Systems", "Data schemas, domain models, data relationships, structural evolution."),
    ("39", "Data Pipelines & Transformation", "Domain IV: Compute, Storage & Data Systems", "Data ingestion, transformation, processing pipelines, reproducible data flows."),
    ("40", "Distributed Systems Engineering", "Domain IV: Compute, Storage & Data Systems", "Distributed coordination, consistency models, replication, synchronization."),
    ("41", "API & Protocol Engineering", "Domain V: Integration, Automation & Experience", "Protocol definitions, API semantics, interoperability, compatibility contracts."),
    ("42", "Integration & Adapter Engineering", "Domain V: Integration, Automation & Experience", "System adapters, connector boundaries, external-system integration."),
    ("43", "Automation & Workflow Engineering", "Domain V: Integration, Automation & Experience", "Reproducible automation, workflow orchestration, task execution controls."),
    ("44", "Developer Experience & Tooling", "Domain V: Integration, Automation & Experience", "Developer interfaces, CLI tooling, SDKs, local development workflows."),
    ("45", "Human Experience & Interaction Architecture", "Domain V: Integration, Automation & Experience", "Human-facing workflows, usability, interaction models, accessibility."),
    ("46", "Discovery & Catalog Engineering", "Domain VI: Intelligence, Evolution & Platform Stewardship", "Resource discovery, registries, indexing, metadata search, catalog integrity."),
    ("47", "Semantic Intelligence & Reasoning", "Domain VI: Intelligence, Evolution & Platform Stewardship", "Semantic interpretation, relationship reasoning, knowledge synthesis, inference boundaries."),
    ("48", "Performance Engineering", "Domain VI: Intelligence, Evolution & Platform Stewardship", "Profiling, benchmarking, optimization, performance budgets and regression analysis."),
    ("49", "Migration & Evolution Engineering", "Domain VI: Intelligence, Evolution & Platform Stewardship", "System migrations, schema evolution, compatibility transitions, deprecation planning."),
    ("50", "Platform Integration & Conformance", "Domain VI: Intelligence, Evolution & Platform Stewardship", "Cross-domain integration assessment, contract conformance, system-wide consistency verification."),
]

BOUNDARY_PAIRS: list[tuple[str, str, str]] = [
    ("01", "06", "Architecture defines structure; systems engineering derives and evaluates requirements."),
    ("02", "23", "Governance defines authority; authorization evaluates permissions under that authority."),
    ("04", "09", "Evidence substantiates claims; verification evaluates requirements and expected behavior."),
    ("08", "17", "Memory owns durable state; content identity owns identity and provenance of content."),
    ("14", "26", "Security architecture designs protections; threat modeling identifies threats and evaluates exposure."),
    ("21", "23", "Identity establishes who or what a principal is; authorization evaluates permitted actions."),
    ("22", "31", "Topology models relationships and federation; network engineering implements connectivity."),
    ("24", "30", "Lifecycle controls artifact transitions; supply-chain security establishes component and build provenance."),
    ("19", "36", "Governance defines resource constraints; scheduling allocates workloads within those constraints."),
    ("46", "47", "Discovery finds resources; semantic intelligence interprets meaning and relationships."),
    ("01", "50", "Architecture defines the design; integration assesses whether implementations work together and conform to their contracts."),
]


def to_slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def build_manifest(workspace_root: Path) -> dict:
    peer_map: dict[str, list[dict[str, str]]] = {sid: [] for sid, _, _, _ in CATALOG}
    for left_id, right_id, rule in BOUNDARY_PAIRS:
        peer_map[left_id].append({"peer_id": right_id, "boundary_rule": rule})
        peer_map[right_id].append({"peer_id": left_id, "boundary_rule": rule})

    skills = []
    for sid, name, domain, resp in CATALOG:
        num = int(sid)
        slug = to_slug(name)
        if (1 <= num <= 10) or (16 <= num <= 25):
            prov_class = "KNOWN_IDENTITY"
            source_ref = f"gemini-skill-set:{sid}:{slug}"
            transfer_status = "TRANSFERRED"
            repo_persistence = "UNKNOWN"
            contract_alignment = "UNKNOWN"
            validation_status = "PLANNED"
            approval_status = "UNAPPROVED"
        elif 11 <= num <= 15:
            prov_class = "UNKNOWN_SOURCE_RECOVERY_REQUIRED"
            source_ref = f"recovery-required:set-{sid}:candidate-{slug}"
            transfer_status = "PENDING_RECOVERY"
            repo_persistence = "UNKNOWN"
            contract_alignment = "UNALIGNED"
            validation_status = "BLOCKED"
            approval_status = "UNAPPROVED"
        else:
            prov_class = "PROPOSED_NOT_YET_AUTHORED"
            source_ref = f"proposed-v1:set-{sid}:{slug}"
            transfer_status = "NOT_APPLICABLE"
            repo_persistence = "MISSING"
            contract_alignment = "UNKNOWN"
            validation_status = "PLANNED"
            approval_status = "UNAPPROVED"

        digest = hashlib.sha256(f"{sid}|{slug}|{resp}|{prov_class}".encode("utf-8")).hexdigest()
        skills.append({
            "id": sid,
            "slug": slug,
            "name": name,
            "domain": domain,
            "primary_responsibility": resp,
            "provenance_class": prov_class,
            "lifecycle_state": "PROPOSED",
            "evidence_state": "PLANNED",
            "package_version": "0.1.0-seed",
            "checksum_sha256": digest,
            "source_ref": source_ref,
            "transfer_status": transfer_status,
            "repo_persistence": repo_persistence,
            "contract_alignment": contract_alignment,
            "validation_status": validation_status,
            "approval_status": approval_status,
            "boundaries": {
                "explicit_exclusions": [
                    "Does not create independent authority or self-approve changes.",
                    "Does not treat test execution or evidence as governance approval.",
                ],
                "non_overlapping_peers": peer_map[sid],
            },
            "contract": {
                "purpose": resp,
                "scope": f"{domain} — skill {sid} ({name}).",
                "exclusions": ["Outside primary_responsibility; hand off to owning skill."],
                "inputs": ["Explicitly typed task context, target identifiers, and governing authority references."],
                "outputs": ["Scoped deliverable, provenance metadata, and verification evidence references."],
                "dependencies": ["Wonderland Constitution and Operating Standard"],
                "validation": ["Schema, boundary, and contract checks defined for this skill."],
                "evidence": ["Recorded execution outputs tied to version, inputs, and environment."],
                "failure_behavior": "Fail closed on missing authority, invalid inputs, or unverified state; record diagnostics without fabricating evidence.",
                "handoffs": ["Explicit downstream skill handoff with defined input/output state."],
            },
        })

    return {
        "schema_version": "1.0.0",
        "registry_id": "wonderland-gemini-skills-v1",
        "workspace_root": str(workspace_root),
        "skills": skills,
    }


def main() -> None:
    root = Path("/Users/Wonderland/wonderland")
    out_path = root / "registry" / "gemini-skills-v1.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    manifest = build_manifest(root)
    out_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(manifest['skills'])} skills to {out_path}")


if __name__ == "__main__":
    main()
