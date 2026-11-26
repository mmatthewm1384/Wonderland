# Content Identity & Provenance

Specify byte-level versus semantic identity explicitly. Canonicalization is required before hashing structured data if semantic identity is intended. Record algorithm/version and canonicalization profile. Avoid ambiguous encodings and implicit newline, Unicode, key-order, or timestamp normalization.

Bind provenance claims to the exact subject digest and record producer/actor identity, method, time, parent/source references, and evidence. A provenance chain is only as strong as its trust roots and verification rules. Detect missing links, prohibited cycles, mismatched subjects, and unverifiable attestations.

Keep concepts separate: **integrity** means content matches expected digest/structure; **authenticity** means evidence supports who/what produced or signed it; **authorization** means policy permits the actor or operation. PASS for one does not imply PASS for the others.
