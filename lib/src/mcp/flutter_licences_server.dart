import 'dart:convert';
import 'package:mcp_dart/mcp_dart.dart';

import 'package:flutter_licences_mcp/src/services/licence_service.dart';

class FlutterLicencesServer {
  FlutterLicencesServer(this._server) {
    _registerTools();
  }

  final McpServer _server;
  final LicenceService _licenceService = LicenceService();

  void _registerTools() {
    _server.registerTool(
      'list_licences',
      description:
          'Scans a Flutter/Dart project and returns a list of all dependencies '
          'with their resolved licence type (e.g. MIT, Apache-2.0, BSD-3-Clause). '
          'Reads pubspec.lock for exact versions when available, otherwise falls '
          'back to pubspec.yaml.',
      inputSchema: ToolInputSchema.fromJson({
        'type': 'object',
        'properties': {
          'rootDir': {
            'type': 'string',
            'description':
                'Absolute path to the Flutter/Dart project root directory. '
                    'Defaults to the current working directory.',
          },
          'includeTransitive': {
            'type': 'boolean',
            'description':
                'When true (default) all transitive dependencies are included. '
                    'Set to false to list only direct dependencies.',
          },
        },
      }),
      callback: (Map<String, Object?> args, dynamic context) async {
        final rootDir = args['rootDir'] as String?;
        final includeTransitive = args['includeTransitive'] as bool? ?? true;
        final result = await _licenceService.listLicences(
          rootDir: rootDir,
          includeTransitive: includeTransitive,
        );
        return CallToolResult(content: [
          TextContent(text: jsonEncode(result)),
        ]);
      },
    );

    _server.registerTool(
      'check_licence_compliance',
      description:
          'Checks whether every dependency in a Flutter/Dart project uses an '
          'approved licence. Returns a structured report split into compliant, '
          'non-compliant, and unknown packages, plus a summary with an overall '
          '"isCompliant" flag. '
          'Convenience aliases are supported: "BSD" matches BSD-2-Clause and '
          'BSD-3-Clause; "GPL" matches GPL-2.0 and GPL-3.0.',
      inputSchema: ToolInputSchema.fromJson({
        'type': 'object',
        'required': ['allowedLicences'],
        'properties': {
          'rootDir': {
            'type': 'string',
            'description':
                'Absolute path to the Flutter/Dart project root directory. '
                    'Defaults to the current working directory.',
          },
          'allowedLicences': {
            'type': 'array',
            'items': {'type': 'string'},
            'description':
                'List of SPDX licence identifiers permitted by your business, '
                    'e.g. ["MIT", "BSD", "Apache-2.0", "ISC"]. '
                    'Comparison is case-insensitive.',
          },
          'includeTransitive': {
            'type': 'boolean',
            'description':
                'When true (default) transitive dependencies are also checked.',
          },
        },
      }),
      callback: (Map<String, Object?> args, dynamic context) async {
        final rootDir = args['rootDir'] as String?;
        final includeTransitive = args['includeTransitive'] as bool? ?? true;
        final rawLicences = args['allowedLicences'];
        final allowedLicences = (rawLicences as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];
        final result = await _licenceService.checkCompliance(
          rootDir: rootDir,
          allowedLicences: allowedLicences,
          includeTransitive: includeTransitive,
        );
        return CallToolResult(content: [
          TextContent(text: jsonEncode(result)),
        ]);
      },
    );
  }
}
