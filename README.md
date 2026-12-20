# TrustTag: Antigravity Starter Kit

This folder is everything Antigravity needs to start building TrustTag the right way: instructions, rules, workflows, specs, a design theme, a security plan, and test plans. Copy it into the root of a new Git repository and open that repository in Antigravity.

TrustTag is a digital warranty platform. Manufacturers register products and approve retailers. Retailers issue warranties to customers by mobile number. Customers keep all warranties in one wallet, renew or extend them, and use an AI assistant for questions and claims. Customers use a mobile app. Businesses and admins use a desktop app. Both are one Flutter codebase on Firebase, with the Gemini API for AI.

## What is in the kit

| File or folder | What it is for |
|---|---|
| `AGENTS.md` | The master instruction file. Antigravity reads it in every conversation. |
| `.agents/rules/` | Short, focused rules: project context, coding standards, design, security, testing, AI. |
| `.agents/workflows/` | Slash commands such as `/scaffold-project`, `/new-feature`, `/run-all-tests`, `/security-review`. |
| `.agents/skills/` | Two skills the agent loads when relevant: warranty domain knowledge and UI review. |
| `docs/00` to `docs/15` | The full specs. The agent reads these before it writes code. |
| `firebase-config/` | Starter Firestore and Storage rules, plus a `.env.example`. |
| `functions-starter/` | Small, tested helper code to copy into `functions/` (dates, serials, phones). |

## How to start (30 minutes)

1. Create an empty Git repository named `trusttag`. Copy this whole kit into its root. Commit.
2. Do the setup in `docs/14-ENVIRONMENT_SETUP.md` (Flutter, Node, Firebase CLI, a Firebase project, Gemini API key).
3. Open the repository in Antigravity. In Customizations, check that the rules and workflows show up. If they do not, rename the `.agents` folder to `.agent` (the older name, still supported for rules) and check again.
4. Open `docs/13-BUILD_PLAN.md`. Paste Prompt 0 into the Agent Manager in Planning mode. Read the plan it produces before you approve it.
5. Work one phase at a time. After each phase run `/run-all-tests`, then commit.

## Ground rules for working with the agent

- One phase per conversation. Small, reviewable steps beat one giant prompt.
- Always read the Implementation Plan artifact first. Reject plans that skip tests or touch security files without saying why.
- The agent never deploys, never edits `firestore.rules` without running the rules tests, and never puts a secret in code. These are written into the rules.
- You review every diff in `firestore.rules`, `storage.rules`, and anything under `functions/src/ai/`.
- If something here looks outdated (package names, model names, plugin support), check the official documentation and tell the agent to update the doc first, then the code.

## Things to verify early

These were written from general knowledge and should be checked in week 1:

- Which Firebase Flutter plugins work on Windows desktop (the design assumes email sign-in and HTTPS calls on desktop).
- The current Gemini model names and the SDK package name. Keep the model name in one config constant.
- The activation settings for rules in your Antigravity version (always on, glob, manual, model decision). The rule files use a `trigger:` line in their header. If your version expects different header keys, set the activation in Customizations, Rules instead.
- Where your Antigravity version looks for workflows and skills. This kit uses `.agents/workflows/` and `.agents/skills/`. If the slash commands do not appear, rename `.agents` to `.agent` or add the files through the Customizations panel.

## Reading order for a human

`00-PROJECT_BRIEF` then `01-REQUIREMENTS` then `02-ARCHITECTURE` then `03-DATA_MODEL` then `05-DESIGN_THEME` then `06-SECURITY` then `13-BUILD_PLAN`.
