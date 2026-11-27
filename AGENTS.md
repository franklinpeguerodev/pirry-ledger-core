# AGENTS.md — Pirry Ledger Mobile

## Project and authority

Pirry Ledger is an ERP used daily from tablets at a fast-food business with two branches. It is also a university project for Programación III at ITLA. Franklin directs the work and makes design decisions. The agent proposes, implements approved changes, and verifies them. Franklin must be able to explain each decision to his professor.

The mobile workspace has three Flutter repositories: `pirry-ledger-core`, `pirry-ledger-standard`, and `pirry-ledger-admin`. Shared mobile code lives in `pirry-ledger-core`. The backend Core is a separate part of the C#/.NET modular monolith. Always identify which Core a requirement refers to.

## Governing rules and sources of truth

- Read the backend repository's `AGENTS.md` at the start of each task. It holds Franklin's permanent project rules. Apply its scope, approval, language, security, testing, Git, documentation, and truthfulness rules to mobile work. For mobile course evidence, follow the Git and course evidence section below. If you cannot locate that file, ask Franklin for its location before making changes.
- Identify the active mobile repository, its current branch, its working tree status, and any local instructions. Read its README and the current iteration document that governs the task. If the iteration is missing, stale, or does not establish mobile scope, ask Franklin.
- Read the requirements index first, then only the requirement files listed for the iteration. Preserve the professor's original Spanish. The assignment brief takes precedence over a requirements file. Bring any other contradiction to Franklin before proceeding.
- Use the actual repository to establish what exists and the README to find its documented entry commands. Never invent paths, commands, packages, versions, API contracts, screens, or results.
- Backend-specific implementation details apply to the backend. Use the Flutter repository's verified tooling, structure, and test setup for mobile work. Do not introduce a mobile equivalent of every backend layer or service.
- An authorization granted for a particular repository, branch, assignment, or operation applies only within its stated scope.

## Mobile boundaries

- Work in the repository named by the task. Before changing another repository, explain why the acceptance criterion requires it and get Franklin's approval.
- Before adding shared code, inspect what `pirry-ledger-core` already exposes and how the affected app consumes it. Propose changes to shared contracts or dependency versions explicitly and identify which apps require verification.
- Use the backend's established public API. If a required operation or response is missing, show Franklin the gap. A mobile task does not authorize a backend change.
- The server enforces authorization on every protected operation. The app may hide unavailable actions for usability and must handle server rejections correctly. Read the actual session contract before implementing login, logout, or invalid-session handling.
- The backend owns business rules and state transitions. Mobile validation can guide input. Display success or a new business state only after the API confirms the operation.
- Keep delivery within invoicing. An invoice may be marked as delivery when issued. Do not introduce customers, addresses, couriers, delivery tracking, inventory, or other future ideas without an explicit change of scope.

## Language, security, and daily use

- Write production identifiers, branch names, and commit subjects in English. Write test names, code comments, and user-visible text in Spanish. Follow Franklin's existing language and naming rules for course deliverables and ADRs.
- Design for the tablet workflow named in the acceptance criterion. Check the affected screen at the relevant tablet size and orientation whenever the change depends on layout or touch interaction.
- Never read `.env`, print credentials, log session tokens, or commit secrets. Inspect configuration names through documented examples and configuration code. Treat values bundled into a mobile app as readable by its users.
- Preserve the backend's security guarantees in the UI. For example, activation resend and password recovery must present the same outcome whether an email exists or not. Show understandable errors in Spanish and keep stack traces, queries, and internal paths out of the interface.
- Follow established time and storage contracts. Ask before introducing local persistence, offline writes, credential storage, or a new session mechanism. Each can change the security model or how the app and server reconcile data.

## Workflow for each requirement

1. Read the requirement and every acceptance criterion. Describe the requested behavior, the affected repository, and what evidence will demonstrate completion.
2. Before writing code, propose the files to touch, relevant design alternatives and trade-offs, verification steps, and scope exclusions. Wait for Franklin's approval.
3. Implement the smallest approved change. Reuse existing components and public contracts. Preserve unrelated work. Ask before installing tools or packages, deleting files, or modifying `docs/`, `.github/`, or `.gitignore`.
4. Use the repository's actual test framework. Keep automated tests independent and name them in Spanish. For new behavior, demonstrate that its test fails for the expected reason before showing it passing. A rejection test must also verify the resulting state and data. Never weaken an existing test to obtain a pass.
5. Run the applicable analysis, tests, and build through verified repository commands. Run commands you add to documentation. Show the commands and relevant real output. Identify checks that require a device, emulator, or another repository and state which ones you actually ran.
6. Check each acceptance criterion against its evidence. A passing build alone does not prove a tablet interaction or an end-to-end flow. Report any unmet or unverified criterion and leave the requirement open.
7. Propose the commit and wait for Franklin. After each step, distinguish what you changed, what you verified, and what still needs verification.

## Git and course evidence

- Confirm the base before creating the first branch. Follow `type/short-description` using `feature`, `chore`, `fix`, or `docs`. Never commit directly to `main` or `develop`.
- Use atomic commits with English imperative subjects. Before proposing a commit, run `git status` and `git diff --staged`. Check new paths with `git check-ignore -v`. Inspect staged content for secrets and unintended generated output.
- Follow Franklin's authorization for the specific mobile repository before pushing or opening a PR. An authorization for backend work does not by itself authorize mobile pushes, PRs, merges, or delivery tags.
- Plan required documentation in the same PR as the behavior change. Identify the governing README, iteration document, and applicable ADR. If a course document lives in another repository, bring that into the plan for approval before editing it.
- For a decision that affects architecture, persistence, protocol, or security, or replaces an earlier decision, present alternatives and wait for Franklin's explicit authorization before writing an ADR. Follow the established ADR format, with an English filename and title and Spanish content.
- Use the course PR template with exactly its four Spanish sections: `Qué cambia`, `Por qué`, `Cómo probarlo`, and `Qué NO incluye`. Describe the requirement in plain language and include reproducible verification evidence.