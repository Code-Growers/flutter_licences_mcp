# Agent Instructions — flutter_licences_mcp

This file steers AI coding agents operating in this repository.
Read it fully before taking any action that involves adding or modifying dependencies.

---

## Licence Policy

This project enforces **permissive-only** open-source licences.
Before adding **any** new package from pub.dev you **must** verify its licence.

### Approved licences

```
MIT, BSD-2-Clause, BSD-3-Clause, Apache-2.0, ISC, Unlicense
```

Shorthand aliases you may pass to `check_licence_compliance`:

```json
["MIT", "BSD", "Apache-2.0", "ISC", "Unlicense"]
```

### Prohibited licences (non-exhaustive)

| Licence             | Reason                                                         |
| ------------------- | -------------------------------------------------------------- |
| GPL-2.0 / GPL-3.0   | Copyleft — requires source distribution of the whole product   |
| AGPL-3.0            | Strong copyleft — also covers network use                      |
| LGPL (any version)  | Copyleft — complicates static linking                          |
| CC-BY-SA / CC-BY-NC | Not designed for software; NC variants prohibit commercial use |
| Unknown             | Cannot be used until verified by a human                       |

---

## Required Workflow When Adding a Package

Follow these steps **in order**. Do not skip or reorder them.

### Step 1 — List current licences (baseline)

```
Tool: list_licences
Arguments: { "rootDir": "<absolute path to project root>" }
```

Review the output. Make a note of any packages already marked `Unknown` or with unusual licence types.

### Step 2 — Add the package to pubspec.yaml

Edit `pubspec.yaml` and run `flutter pub get` (or `dart pub get`).

### Step 3 — Check compliance after adding

```
Tool: check_licence_compliance
Arguments: {
  "rootDir": "<absolute path to project root>",
  "allowedLicences": ["MIT", "BSD", "Apache-2.0", "ISC", "Unlicense"]
}
```

### Step 4 — Evaluate the result

| `summary.isCompliant` | `summary.unknown` | Action                                                                                                                           |
| --------------------- | ----------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `true`                | `0`               | ✅ Proceed. Commit the change.                                                                                                   |
| `true`                | `> 0`             | ⚠️ Stop. Inform the user which packages are `Unknown`. Do not commit until a human confirms.                                     |
| `false`               | any               | ❌ Revert the pubspec change. Inform the user of the non-compliant package(s) and suggest a compliant alternative if one exists. |

---

## Suggesting Alternatives

If a package fails compliance, search pub.dev for an alternative that:

1. Provides equivalent functionality.
2. Has an approved licence.

Present the alternative(s) to the user with a brief comparison before proceeding.

---

## Scope

These rules apply to:

- `dependencies` (always enforced)
- `dev_dependencies` (enforced by default; ask the user if they wish to exempt dev-only dependencies)
- Transitive dependencies resolved by `pubspec.lock` (always include `includeTransitive: true`)

---

## Tooling Reference

MCP server: **flutter_licences_mcp**

| Tool                       | Purpose                                             |
| -------------------------- | --------------------------------------------------- |
| `list_licences`            | Returns all resolved dependencies with licence info |
| `check_licence_compliance` | Returns a compliance report against an allowed list |

Both tools accept an optional `rootDir` (defaults to the current working directory) and `includeTransitive` (defaults to `true`).
