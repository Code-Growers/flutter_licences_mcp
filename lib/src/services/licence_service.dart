import 'dart:io';
import 'package:dart_pubspec_licenses/dart_pubspec_licenses.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Compact per-package licence info returned by our MCP tools.
/// Full licence text is intentionally omitted to keep AI context windows small.
typedef PackageLicence = Map<String, dynamic>;

class LicenceService {
  /// Lists licences for all packages in the project at [rootDir].
  ///
  /// Requires a valid `pubspec.yaml` (and a resolved `pubspec.lock`) in
  /// [rootDir]. Packages are deduplicated by name and sorted alphabetically.
  /// Every locked package except SDK packages is listed; a package that cannot
  /// be loaded has the licence type `Unknown`.
  /// Full licence text is NOT included — only the compact SPDX identifiers,
  /// so the output stays concise for AI agent context windows.
  ///
  /// Set [includeTransitive] to `false` to return only direct + dev
  /// dependencies (excludes transitive packages).
  Future<List<PackageLicence>> listLicences({
    String? rootDir,
    bool includeTransitive = true,
  }) async {
    final project = await _loadProject(rootDir);
    return _buildList(project, includeTransitive: includeTransitive);
  }

  /// Checks every dependency against [allowedLicences] and returns a
  /// structured compliance report.
  ///
  /// Convenience aliases: `"BSD"` matches `BSD-2-Clause` and `BSD-3-Clause`;
  /// `"GPL"` matches `GPL-2.0` and `GPL-3.0`. Comparison is case-insensitive.
  Future<Map<String, dynamic>> checkCompliance({
    String? rootDir,
    required List<String> allowedLicences,
    bool includeTransitive = true,
  }) async {
    final all = await listLicences(
        rootDir: rootDir, includeTransitive: includeTransitive);

    final normalised = _expandAliases(allowedLicences);

    final compliant = <PackageLicence>[];
    final nonCompliant = <PackageLicence>[];
    final unknown = <PackageLicence>[];

    for (final pkg in all) {
      final identifiers = pkg['spdxIdentifiers'] as List<dynamic>;
      if (identifiers.isEmpty) {
        unknown.add(pkg);
      } else if (identifiers
          .every((id) => normalised.contains((id as String).toLowerCase()))) {
        compliant.add(pkg);
      } else {
        nonCompliant.add(pkg);
      }
    }

    return {
      'compliant': compliant,
      'nonCompliant': nonCompliant,
      'unknown': unknown,
      'summary': {
        'total': all.length,
        'compliant': compliant.length,
        'nonCompliant': nonCompliant.length,
        'unknown': unknown.length,
        'isCompliant': nonCompliant.isEmpty,
        'allowedLicences': allowedLicences,
      }
    };
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  Future<ProjectStructure> _loadProject(String? rootDir) async {
    final directory = rootDir != null ? Directory(rootDir) : Directory.current;
    final pubspecYamlPath = p.join(directory.path, 'pubspec.yaml');

    if (!File(pubspecYamlPath).existsSync()) {
      throw Exception('pubspec.yaml not found in: ${directory.path}');
    }

    return listDependencies(pubspecYamlPath: pubspecYamlPath);
  }

  List<PackageLicence> _buildList(
    ProjectStructure project, {
    required bool includeTransitive,
  }) {
    // Build sets of direct / dev dependency names for classification
    final directNames = _dependencyNames(project, 'dependencies');
    final devNames = _dependencyNames(project, 'dev_dependencies');

    String dependencyType(String name) => directNames.contains(name)
        ? 'direct'
        : devNames.contains(name)
            ? 'dev'
            : 'transitive';

    final lockFile = File(project.pubspecLockPath);
    final locked = loadYaml(lockFile.readAsStringSync())['packages'] as Map;

    // Deduplicate by name (the same package can appear via multiple dep paths)
    final seen = <String>{};
    final results = <PackageLicence>[];

    for (final pkg in project.allDependencies) {
      // Skip SDK packages (dart, flutter) — not user-installed.
      // `pkg.isSdk` is also true for path dependencies, so ask the lockfile.
      if (locked[pkg.name]?['source'] == 'sdk') continue;
      // Skip duplicates
      if (!seen.add(pkg.name)) continue;

      final depType = dependencyType(pkg.name);

      if (!includeTransitive && depType == 'transitive') continue;

      results.add({
        'package': pkg.name,
        'version': pkg.version ?? 'unknown',
        'dependencyType': depType,
        // SPDX list is authoritative; empty list means licence undetected
        'spdxIdentifiers': pkg.spdxIdentifiers,
        // Compact human-readable summary — first SPDX id or 'Unknown'
        'licenceType': pkg.spdxIdentifiers.isNotEmpty
            ? pkg.spdxIdentifiers.join(', ')
            : 'Unknown',
        'repository': pkg.repository ?? pkg.homepage,
      });
    }

    // `listDependencies` leaves out packages it cannot load
    for (final MapEntry(key: name as String, value: entry) in locked.entries) {
      if (entry['source'] == 'sdk' || !seen.add(name)) continue;

      final depType = dependencyType(name);
      if (!includeTransitive && depType == 'transitive') continue;

      results.add({
        'package': name,
        'version': entry['version'] ?? 'unknown',
        'dependencyType': depType,
        'spdxIdentifiers': <String>[],
        'licenceType': 'Unknown',
        'repository': null,
      });
    }

    results.sort(
        (a, b) => (a['package'] as String).compareTo(b['package'] as String));
    return results;
  }

  Set<String> _dependencyNames(ProjectStructure project, String section) => {
        ...?(project.package.pubspec?[section] as Map?)?.keys.cast<String>(),
      };

  Set<String> _expandAliases(List<String> licences) {
    final result = <String>{};
    for (final l in licences) {
      final lower = l.toLowerCase();
      result.add(lower);
      if (lower == 'bsd') result.addAll(['bsd-2-clause', 'bsd-3-clause']);
      if (lower == 'gpl') result.addAll(['gpl-2.0', 'gpl-3.0']);
      if (lower == 'lgpl') result.addAll(['lgpl-2.1', 'lgpl-3.0']);
    }
    return result;
  }
}
