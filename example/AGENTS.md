## Licence Policy

When adding a new pub.dev package, edit `pubspec.yaml` and run `flutter pub get` (or `dart pub get`).
Before committing, call the `check_licence_compliance` MCP tool
with `allowedLicences: ["MIT", "BSD", "Apache-2.0", "ISC"]`.
The tool only sees packages that are already in `pubspec.lock`.

- If `isCompliant` is `false`, revert the change. Inform the user.
- If `licenceType` is `Unknown`, do not commit. Ask the user to verify before proceeding.
