enum TestStatus {
  pending,
  running,
  passed,
  failed,
  skipped,
}

abstract class TestNode {
  int id; // ID can change between runs
  final String name;
  TestNode? parent;
  TestStatus status = TestStatus.pending;
  bool isExpanded = true;
  final List<String> errors = [];
  final List<String> messages = [];

  TestNode({required this.id, required this.name, this.parent});

  bool get isVisible {
    if (parent == null) return true;
    return parent!.isExpanded && parent!.isVisible;
  }

  void reset() {
    status = TestStatus.pending;
    errors.clear();
    messages.clear();
  }

  /// A stable key to identify this node across different runs.
  String get key;
}

class TestSuite extends TestNode {
  final String path;
  final List<TestNode> children = [];

  TestSuite({required int id, required String name, required this.path})
      : super(id: id, name: name);

  @override
  String get key => 'suite:$path';
}

class TestGroup extends TestNode {
  final List<TestNode> children = [];

  TestGroup({required int id, required String name, TestNode? parent})
      : super(id: id, name: name, parent: parent);

  @override
  String get key => 'group:${parent?.key}:$name';
}

class TestCase extends TestNode {
  TestCase({required int id, required String name, TestNode? parent})
      : super(id: id, name: name, parent: parent);

  @override
  String get key => 'test:${parent?.key}:$name';
}
