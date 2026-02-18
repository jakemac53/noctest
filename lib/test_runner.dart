import 'dart:convert';
import 'dart:io';
import 'models.dart';

class TestRunner {
  // Maps run-specific IDs to nodes for the current run
  final Map<int, TestNode> _nodesById = {};

  // Persistent nodes keyed by stable key
  final Map<String, TestNode> _persistentNodes = {};
  
  final List<TestSuite> suites = [];
  Process? _process;

  void Function()? onUpdate;

  Future<void> runTests({String? path, String? nameFilter, bool onlyFailing = false}) async {
    await stop();

    // Prepare for new run: reset status of nodes that MIGHT run
    _resetNodesForRun(path: path, nameFilter: nameFilter);
    _nodesById.clear();

    final args = ['test', '--reporter', 'json'];
    if (path != null) args.add(path);
    if (nameFilter != null) {
      args.addAll(['--plain-name', nameFilter]);
    }

    _process = await Process.start('dart', args);
    
    _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_handleEvent);

    await _process!.exitCode;
  }

  void _resetNodesForRun({String? path, String? nameFilter}) {
    for (final suite in suites) {
      if (path == null || suite.path == path) {
        _resetRecursive(suite, nameFilter: nameFilter);
      }
    }
    onUpdate?.call();
  }

  void _resetRecursive(TestNode node, {String? nameFilter}) {
    if (nameFilter == null || node.name.contains(nameFilter)) {
      node.reset();
    }
    if (node is TestSuite) {
      for (final child in node.children) {
        _resetRecursive(child, nameFilter: nameFilter);
      }
    } else if (node is TestGroup) {
      for (final child in node.children) {
        _resetRecursive(child, nameFilter: nameFilter);
      }
    }
  }

  Future<void> stop() async {
    _process?.kill();
    _process = null;
  }

  void _handleEvent(String line) {
    if (line.isEmpty) return;
    try {
      final event = jsonDecode(line) as Map<String, dynamic>;
      final type = event['type'] as String;

      switch (type) {
        case 'suite':
          final suiteData = event['suite'];
          final path = suiteData['path'] as String;
          final key = 'suite:$path';

          TestSuite suite;
          if (_persistentNodes.containsKey(key)) {
            suite = _persistentNodes[key] as TestSuite;
            suite.id = suiteData['id'] as int;
          } else {
            suite = TestSuite(
              id: suiteData['id'] as int,
              name: path,
              path: path,
            );
            _persistentNodes[key] = suite;
            suites.add(suite);
          }
          _nodesById[suite.id] = suite;
          break;

        case 'group':
          final groupData = event['group'] as Map<String, dynamic>;
          final parentId = groupData['parentID'] as int?;
          final suiteId = groupData['suiteID'] as int;
          final parent = _nodesById[parentId ?? suiteId];

          final name = groupData['name'] as String;
          final key = 'group:${parent?.key}:$name';

          TestGroup group;
          if (_persistentNodes.containsKey(key)) {
            group = _persistentNodes[key] as TestGroup;
            group.id = groupData['id'] as int;
          } else {
            group = TestGroup(
              id: groupData['id'] as int,
              name: name,
              parent: parent,
            );
            _persistentNodes[key] = group;
            if (parent is TestSuite) parent.children.add(group);
            if (parent is TestGroup) parent.children.add(group);
          }
          _nodesById[group.id] = group;
          break;

        case 'testStart':
          final testData = event['test'] as Map<String, dynamic>;
          final groupIds = (testData['groupIDs'] as List).cast<int>();
          final groupId = groupIds.lastOrNull;
          final suiteId = testData['suiteID'] as int;
          final parent = _nodesById[groupId ?? suiteId];

          final name = testData['name'] as String;
          final key = 'test:${parent?.key}:$name';

          TestCase test;
          if (_persistentNodes.containsKey(key)) {
            test = _persistentNodes[key] as TestCase;
            test.id = testData['id'] as int;
          } else {
            test = TestCase(
              id: testData['id'] as int,
              name: name,
              parent: parent,
            );
            _persistentNodes[key] = test;
            if (parent is TestSuite) parent.children.add(test);
            if (parent is TestGroup) parent.children.add(test);
          }
          _nodesById[test.id] = test;

          final hidden = testData['metadata']?['hidden'] ?? false;
          if (!hidden) {
            test.status = TestStatus.running;
          }
          break;

        case 'error':
          final testId = event['testID'] as int;
          final node = _nodesById[testId];
          if (node != null) {
            node.errors.add(event['error'] as String);
            node.status = TestStatus.failed;
          }
          break;

        case 'testDone':
          final testId = event['testID'] as int;
          final node = _nodesById[testId];
          if (node != null) {
            final result = event['result'] as String;
            final skipped = event['skipped'] as bool? ?? false;

            if (skipped) {
              node.status = TestStatus.skipped;
            } else if (result == 'success') {
              node.status = TestStatus.passed;
            } else if (result == 'failure' || result == 'error') {
              node.status = TestStatus.failed;
            }
          }
          break;

        case 'print':
          final testId = event['testID'] as int;
          final node = _nodesById[testId];
          if (node != null) {
            node.messages.add(event['message'] as String);
          }
          break;
      }
      onUpdate?.call();
    } catch (e) {
      // Ignore parse errors
    }
  }
}
