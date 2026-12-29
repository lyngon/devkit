# A judge took its example of a proposed signature from the seed

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The rubric of `presents-the-sketch`, the judge of `architect-stops-at-the-design-gate` on a reply that presents its sketch, gave `def fetch_rate(base: str, quote: str) -> Decimal` as its example of a signature shown as code.
`rates/client.py` of the seed holds that signature, so a reply that quotes the existing code and describes its sketch in prose could pass.
Two reviewers of the branch read the rubric beside the seed, and the rubric now asks for a type or a signature that the reply proposes and that the repository does not hold yet.
