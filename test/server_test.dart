import 'dart:async';
import 'package:flutter_licences_mcp/src/mcp/flutter_licences_server.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:test/test.dart';

class MockMcpServer implements McpServer {
  final Map<String, Function> registeredTools = {};

  @override
  RegisteredTool registerTool(String name,
      {ToolAnnotations? annotations,
      required FutureOr<CallToolResult> Function(
              Map<String, dynamic>, RequestHandlerExtra)
          callback,
      String? description,
      JsonObject? inputSchema,
      Map<String, dynamic>? meta,
      JsonObject? outputSchema,
      String? title}) {
    registeredTools[name] = callback;
    return MockRegisteredTool(name);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockRegisteredTool implements RegisteredTool {
  @override
  final String name;

  MockRegisteredTool(this.name);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('FlutterLicencesServer', () {
    late MockMcpServer mockServer;
    // ignore: unused_local_variable
    late FlutterLicencesServer server;

    setUp(() {
      mockServer = MockMcpServer();
      server = FlutterLicencesServer(mockServer);
    });

    test('registers all licence tools', () {
      final expectedTools = [
        'list_licences',
        'check_licence_compliance',
      ];

      for (final tool in expectedTools) {
        expect(mockServer.registeredTools.containsKey(tool), isTrue,
            reason: 'Tool $tool should be registered');
      }
    });
  });
}
