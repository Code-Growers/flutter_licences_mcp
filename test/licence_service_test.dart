import 'package:flutter_licences_mcp/src/services/licence_service.dart';
import 'package:test/test.dart';
import 'dart:io';
import 'package:path/path.dart' as p;

void main() {
  group('LicenceService', () {
    late LicenceService service;
    late String exampleDir;

    setUp(() {
      service = LicenceService();
      exampleDir = p.join(Directory.current.path, 'example');
    });

    test('listLicences returns packages with expected fields', () async {
      final lockFile = File(p.join(exampleDir, 'pubspec.lock'));
      if (!lockFile.existsSync()) {
        return; // skip if not yet `flutter pub get`-ed
      }

      final results = await service.listLicences(rootDir: exampleDir);

      expect(results, isNotEmpty, reason: 'Should return at least one package');

      // No duplicates by package name
      final names = results.map((p) => p['package'] as String).toList();
      expect(names.toSet().length, equals(names.length),
          reason: 'Packages must be deduplicated');

      for (final pkg in results) {
        expect(pkg['package'], isA<String>());
        expect(pkg['version'], isA<String>());
        expect(pkg['licenceType'], isA<String>());
        expect(pkg['dependencyType'], isA<String>());
        expect(pkg['spdxIdentifiers'], isA<List>(),
            reason: 'spdxIdentifiers must be a List (may be empty)');
      }
    });

    test('listLicences excludes transitive when includeTransitive=false',
        () async {
      final lockFile = File(p.join(exampleDir, 'pubspec.lock'));
      if (!lockFile.existsSync()) return;

      final all = await service.listLicences(rootDir: exampleDir);
      final directOnly = await service.listLicences(
          rootDir: exampleDir, includeTransitive: false);

      expect(directOnly.length, lessThan(all.length),
          reason: 'Filtering out transitives must reduce count');
      expect(
          directOnly.every((p) =>
              p['dependencyType'] == 'direct' || p['dependencyType'] == 'dev'),
          isTrue);
    });

    test('checkCompliance identifies non-compliant packages', () async {
      final lockFile = File(p.join(exampleDir, 'pubspec.lock'));
      if (!lockFile.existsSync()) return;

      // Allowing only MIT will flag BSD-3-Clause packages
      final result = await service.checkCompliance(
        rootDir: exampleDir,
        allowedLicences: ['MIT'],
      );

      final summary = result['summary'] as Map<String, dynamic>;
      expect(summary['total'], greaterThan(0));
      expect(summary.containsKey('isCompliant'), isTrue);
    });

    test('checkCompliance passes with broad allowed list', () async {
      final lockFile = File(p.join(exampleDir, 'pubspec.lock'));
      if (!lockFile.existsSync()) return;

      final result = await service.checkCompliance(
        rootDir: exampleDir,
        allowedLicences: ['MIT', 'BSD', 'Apache-2.0', 'ISC', 'Zlib'],
      );

      final summary = result['summary'] as Map<String, dynamic>;
      expect(summary['nonCompliant'], equals(0));
      expect(summary['isCompliant'], isTrue);
    });

    test('BSD alias expands to BSD-2-Clause and BSD-3-Clause', () async {
      final lockFile = File(p.join(exampleDir, 'pubspec.lock'));
      if (!lockFile.existsSync()) return;

      // If BSD alias works, a project with BSD-3-Clause packages should pass
      final result = await service.checkCompliance(
        rootDir: exampleDir,
        allowedLicences: ['BSD'],
      );

      // Packages whose ONLY identifiers are BSD-2 or BSD-3 must not be non-compliant.
      // Mixed-licence packages (e.g. Zlib+BSD-3-Clause) may still appear because
      // the non-BSD identifier is not in the allowed list — that is correct behaviour.
      final nonCompliant = result['nonCompliant'] as List<dynamic>;
      final purelyBsdNonCompliant = nonCompliant.where((p) {
        final ids = (p['spdxIdentifiers'] as List).cast<String>();
        return ids.isNotEmpty && ids.every((id) => id.startsWith('BSD-'));
      });
      expect(purelyBsdNonCompliant, isEmpty,
          reason: 'BSD alias should cover BSD-2-Clause and BSD-3-Clause');
    });

    group('covers every locked package', () {
      late Directory tempDir;
      late String projectDir;

      setUp(() {
        tempDir = Directory.systemTemp.createTempSync('licence_service_test');
        projectDir = p.join(tempDir.path, 'app');
        Directory(projectDir).createSync();

        final localDir = Directory(p.join(tempDir.path, 'local_package'))
          ..createSync();
        File(p.join(localDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: local_package
description: A package next to the project.
version: 1.2.3
''');
        // The licence of this repository is MIT
        File('LICENSE').copySync(p.join(localDir.path, 'LICENSE'));

        File(p.join(projectDir, 'pubspec.yaml')).writeAsStringSync('''
name: app
description: A test project.
dependencies:
  flutter:
    sdk: flutter
  local_package:
    path: ../local_package
dev_dependencies:
  not_in_cache_dev: any
''');
        File(p.join(projectDir, 'pubspec.lock')).writeAsStringSync('''
packages:
  flutter:
    dependency: "direct main"
    description: flutter
    source: sdk
    version: "0.0.0"
  local_package:
    dependency: "direct main"
    description:
      path: "../local_package"
      relative: true
    source: path
    version: "1.2.3"
  not_in_cache:
    dependency: transitive
    description:
      name: not_in_cache
      url: "https://pub.dev"
    source: hosted
    version: "0.0.0-missing"
  not_in_cache_dev:
    dependency: "direct dev"
    description:
      name: not_in_cache_dev
      url: "https://pub.dev"
    source: hosted
    version: "0.0.0-missing"
''');
      });

      tearDown(() => tempDir.deleteSync(recursive: true));

      List<String> names(Object? packages) => [
            for (final pkg in packages as List) pkg['package'] as String,
          ];

      test('checkCompliance checks path dependencies', () async {
        final result = await service.checkCompliance(
          rootDir: projectDir,
          allowedLicences: ['Apache-2.0'],
        );

        expect(names(result['nonCompliant']), equals(['local_package']));
        expect((result['summary'] as Map)['isCompliant'], isFalse);
      });

      test('checkCompliance reports packages it cannot load as unknown',
          () async {
        final result = await service.checkCompliance(
          rootDir: projectDir,
          allowedLicences: ['MIT'],
        );

        expect(names(result['unknown']),
            equals(['not_in_cache', 'not_in_cache_dev']));
        expect((result['summary'] as Map)['unknown'], equals(2));
      });

      test('listLicences keeps the dependency type and leaves out the SDK',
          () async {
        final all = await service.listLicences(rootDir: projectDir);
        final directOnly = await service.listLicences(
            rootDir: projectDir, includeTransitive: false);

        expect({
          for (final pkg in all) pkg['package']: pkg['dependencyType']
        }, {
          'local_package': 'direct',
          'not_in_cache': 'transitive',
          'not_in_cache_dev': 'dev',
        });
        expect(
            names(directOnly), equals(['local_package', 'not_in_cache_dev']));
      });
    });
  });
}
