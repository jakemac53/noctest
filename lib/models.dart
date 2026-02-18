enum TestStatus {
  pending,
  running,
  passed,
  failed,
  skipped,
}

class StatusCounts {
  int passed = 0;
  int failed = 0;
  int running = 0;
  int skipped = 0;
  int pending = 0;

  bool get isEmpty =>
      passed == 0 &&
      failed == 0 &&
      running == 0 &&
      skipped == 0 &&
      pending == 0;

  void add(StatusCounts other) {
    passed += other.passed;
    failed += other.failed;
    running += other.running;
    skipped += other.skipped;
    pending += other.pending;
  }
}

abstract class TestNode {
  int id;
  String name;
  String fullName;
  TestNode? parent;
  TestStatus status = TestStatus.pending;
  bool isExpanded = true;
  final List<String> errors = [];
  final List<String> messages = [];

  TestNode({
    required this.id,
    required this.name,
    required this.fullName,
    this.parent,
  });

  String get key;

  void reset() {
    status = TestStatus.pending;
    errors.clear();
    messages.clear();
  }

  StatusCounts getCounts();
}

class TestSuite extends TestNode {
  final String path;
  final List<TestNode> children = [];

  TestSuite({required super.id, required super.name, required this.path})
    : super(fullName: path);

  @override
  String get key => 'suite:$path';

  @override
  StatusCounts getCounts() {
    final counts = StatusCounts();
    if (children.isEmpty) {
      if (status == TestStatus.running) counts.running++;
      if (status == TestStatus.failed) counts.failed++;
    } else {
      for (final child in children) {
        counts.add(child.getCounts());
      }
    }
    return counts;
  }
}

class TestGroup extends TestNode {
  final List<TestNode> children = [];

  TestGroup({
    required super.id,
    required super.name,
    required super.fullName,
    super.parent,
  });

  @override
  String get key => 'group:${parent?.key}:$name';

  @override
  StatusCounts getCounts() {
    final counts = StatusCounts();
    if (children.isEmpty) {
      if (status == TestStatus.running) counts.running++;
      if (status == TestStatus.failed) counts.failed++;
    } else {
      for (final child in children) {
        counts.add(child.getCounts());
      }
    }
    return counts;
  }
}

class TestCase extends TestNode {
  TestCase({
    required super.id,
    required super.name,
    required super.fullName,
    super.parent,
  });

  @override
  String get key => 'test:${parent?.key}:$name';

  @override
  StatusCounts getCounts() {
    final counts = StatusCounts();
    switch (status) {
      case TestStatus.passed:
        counts.passed++;
        break;
      case TestStatus.failed:
        counts.failed++;
        break;
      case TestStatus.running:
        counts.running++;
        break;
      case TestStatus.skipped:
        counts.skipped++;
        break;
      case TestStatus.pending:
        counts.pending++;
        break;
    }
    return counts;
  }
}
