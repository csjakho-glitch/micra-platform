# MICRA MASTER SKILL LIBRARY v1.0

**Status:** WORKING BASELINE — NOT FROZEN  
**Owner:** PT JAKHO INTI SUKSES  
**Architecture:** Hybrid Master Agent + modular specialist skills  
**Knowledge storage:** Notion + GitHub  
**Initial scope:** All 10 specialist domains  
**First detailed skill:** MICRA-SK-01 Aquaculture Engineering

## 1. Purpose
Establish a governed, reusable AI specialist ecosystem supporting MICRA's regenerative aquaculture development, engineering, operations, digital platform, commercial development and institutional work.

## 2. Architecture
- **MICRA Master Agent:** interprets assignments, selects specialist skills, sequences work, resolves cross-domain dependencies and consolidates outputs.
- **Specialist Skills:** ten independently callable domain skills with explicit scope, inputs, methods, deliverables and authority limits.
- **Shared Knowledge Base:** approved MICRA decisions, standards, controlled references and evidence.
- **Human governance:** designated MICRA decision-makers retain approval authority for baseline changes, safety-critical designs, financial commitments, external submissions and production actions.

## 3. Hybrid storage responsibilities
### Notion — governed knowledge
Store the skill registry, decision records, approved master standards, SOPs, technical references, review records and knowledge articles. Drafts must remain separate from frozen baseline collections.

### GitHub — versioned skill source
Store machine-readable/reusable skill definitions, Markdown instructions, schemas, examples, validation cases, changelog and review history. Work in a dedicated documentation branch; do not merge or deploy without explicit approval.

## 4. Specialist registry

| ID | Skill | Primary scope | Initial status |
|---|---|---|---|
| MICRA-SK-01 | Aquaculture Engineering | Pond, hydraulic, civil, cluster and retrofit engineering | IN DEVELOPMENT |
| MICRA-SK-02 | Mechanical & Product R&D | Harvest machinery, biomass monitor, mechanical design and prototyping | PLANNED |
| MICRA-SK-03 | Aquaculture Science | Shrimp/fish biology, water quality, nutrition and biosecurity | PLANNED |
| MICRA-SK-04 | Farm & Cluster Operations | Farm assessment, production, SOP and cluster operations | PLANNED |
| MICRA-SK-05 | Software & Platform Architect | Product architecture, Agile MVP, application and integration | PLANNED |
| MICRA-SK-06 | AI, IoT & Data Intelligence | Computer vision, sensors, data fusion and decision support | PLANNED |
| MICRA-SK-07 | Business & Investment Strategy | KSO, financial model, CAPEX/OPEX and investor strategy | PLANNED |
| MICRA-SK-08 | ESG & Regenerative Aquaculture | Environmental risk, EbA, biodiversity and impact measurement | PLANNED |
| MICRA-SK-09 | Grant & Institutional Development | Grant design, theory of change, logframe, M&E and partnerships | PLANNED |
| MICRA-SK-10 | Project Governance & Quality Assurance | Lifecycle, risk, procurement, QA and document control | PLANNED |

## 5. Skill maturity
- **Level 1 — Prompt:** role, scope, reasoning procedure and output contract.
- **Level 2 — Knowledge:** approved references, SOPs, formulas, evidence requirements and validation rules.
- **Level 3 — Agentic:** authorised tools and repeatable workflows with observable completion checks and human approval gates.

A skill must not be described as Level 2 or Level 3 until its knowledge sources or tool workflows have actually been connected and tested.

## 6. Common skill contract
Every skill must define: identity and version; purpose; activation scope and exclusions; required inputs; authoritative sources; procedure; methods and calculations; tools and permissions; deliverables; quality checks; escalation conditions; and change history.

## 7. Governance rules
1. Approved MICRA master decisions outrank generic model knowledge and unapproved proposals.
2. Distinguish verified facts, user-approved decisions, assumptions, estimates, simulations and recommendations.
3. Never invent field measurements, standards, citations, costs, equipment specifications or test results.
4. Preserve units, formulae, input values, calculation steps and uncertainty.
5. Identify source, version and date for standards and external references.
6. A specialist may recommend a change but cannot silently amend a frozen MICRA baseline.
7. Frozen documents are immutable; proposed changes require a new version and cross-reference review.
8. Production, Supabase, deployment, external communications, purchases and financial commitments require explicit authority and approval.
9. When sources conflict, report the conflict and escalate; do not silently choose a convenient interpretation.
10. Do not claim that a skill, test, workflow or integration has run unless it actually has.

## 8. Knowledge authority
Use the MICRA authority chain where applicable:
Master Architecture → Master Data / System of Record → Physical DB / ERD → API / OpenAPI → Data Quality → Digital Farm Twin → Risk Engine → Engineering / Retrofit → implementation mapping.

The chain is a source-authority rule for platform and engineering references; it does not make every document applicable to every task.

## 9. Versioning
Use semantic versions for skill content. Record date, author/reviewer where known, summary of change, affected references, validation status and migration notes. Never overwrite frozen source artifacts.

## 10. Initial implementation boundary
This library is a documentation and reusable-instruction initiative. It does not authorise application-code changes, database/schema changes, Supabase operations, deployment, production access or changes to frozen MICRA baselines.

## 11. Current rollout
All ten domains are approved for staged development. SK-01 is the first detailed skill. The other nine remain registry entries until their scope and reusable procedures are authored and reviewed.

## 12. Acceptance criteria
- All ten skills have unique IDs and non-overlapping primary scopes.
- Master Agent routing and escalation rules are documented.
- Each skill has an executable instruction set and required-input contract.
- Source-of-truth and version links are traceable.
- Representative and missing-input scenarios are reviewed.
- No unapproved production or baseline changes occur.
