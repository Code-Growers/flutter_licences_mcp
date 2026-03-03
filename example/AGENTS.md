## Licence Policy

Before adding any new pub.dev package, call the `check_licence_compliance` MCP tool
with `allowedLicences: ["MIT", "BSD", "Apache-2.0", "ISC"]`.

- If `isCompliant` is `false`, do NOT add the package. Inform the user.
- If `licenceType` is `Unknown`, ask the user to verify before proceeding.
