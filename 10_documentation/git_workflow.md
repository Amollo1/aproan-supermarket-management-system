# Git Workflow

## Branching
- `main` always holds a working state.
- Work on short-lived branches: `phase-1-requirements`, `phase-4-schema`, then merge by pull request (self-review is still worth doing).

## Commit messages (Conventional Commits)
`docs: add business rules catalogue`
`feat(db): create inventory schema migration`
`test: add ledger reconciliation check`
`fix(db): correct price overlap constraint`

## Phase definition of done
1. Deliverables committed
2. Self-review against the checklist in the phase
3. README roadmap updated
4. Annotated tag created, for example `git tag -a v0.1-requirements -m "Phase 1 complete"`

## First push
```bash
cd aproan-supermarket-management-system
git init -b main
git add .
git commit -m "chore: initial repository skeleton and Docker setup"
git tag -a v0.0-setup -m "Phase 0 complete"
git remote add origin https://github.com/<your-username>/aproan-supermarket-management-system.git
git push -u origin main --tags
```
