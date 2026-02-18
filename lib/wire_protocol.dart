/// Extension types for the JSON wire protocol used by `dart test`.
///
/// See https://github.com/dart-lang/test/blob/master/pkgs/test/doc/json_reporter.md
library;

extension type TestEvent(Map<String, dynamic> map) {
  String get type => map['type'] as String;
  int get time => map['time'] as int;

  // Type checks
  bool get isStart => type == 'start';
  bool get isAllSuites => type == 'allSuites';
  bool get isSuite => type == 'suite';
  bool get isGroup => type == 'group';
  bool get isTestStart => type == 'testStart';
  bool get isPrint => type == 'print';
  bool get isError => type == 'error';
  bool get isTestDone => type == 'testDone';
  bool get isDone => type == 'done';
  bool get isDebug => type == 'debug';

  // Casting helpers
  SuiteEvent get asSuite => SuiteEvent(map);
  GroupEvent get asGroup => GroupEvent(map);
  TestStartEvent get asTestStart => TestStartEvent(map);
  PrintEvent get asPrint => PrintEvent(map);
  ErrorEvent get asError => ErrorEvent(map);
  TestDoneEvent get asTestDone => TestDoneEvent(map);
  DoneEvent get asDone => DoneEvent(map);
}

extension type StartEvent(Map<String, dynamic> map) implements TestEvent {
  String get protocolVersion => map['protocolVersion'] as String;
  String get runnerVersion => map['runnerVersion'] as String;
  int get pid => map['pid'] as int;
}

extension type SuiteEvent(Map<String, dynamic> map) implements TestEvent {
  Suite get suite => Suite(map['suite'] as Map<String, dynamic>);
}

extension type GroupEvent(Map<String, dynamic> map) implements TestEvent {
  Group get group => Group(map['group'] as Map<String, dynamic>);
}

extension type TestStartEvent(Map<String, dynamic> map) implements TestEvent {
  Test get test => Test(map['test'] as Map<String, dynamic>);
}

extension type PrintEvent(Map<String, dynamic> map) implements TestEvent {
  int get testID => map['testID'] as int;
  String get messageType => map['messageType'] as String;
  String get message => map['message'] as String;
}

extension type ErrorEvent(Map<String, dynamic> map) implements TestEvent {
  int get testID => map['testID'] as int;
  String get error => map['error'] as String;
  String? get stackTrace => map['stackTrace'] as String?;
  bool get isFailure => map['isFailure'] as bool;
}

extension type TestDoneEvent(Map<String, dynamic> map) implements TestEvent {
  int get testID => map['testID'] as int;
  String get result => map['result'] as String; // "success", "failure", "error"
  bool get hidden => map['hidden'] as bool? ?? false;
  bool get skipped => map['skipped'] as bool? ?? false;
}

extension type DoneEvent(Map<String, dynamic> map) implements TestEvent {
  bool? get success => map['success'] as bool?;
}

// Data models

extension type Suite(Map<String, dynamic> map) {
  int get id => map['id'] as int;
  String get platform => map['platform'] as String;
  String get path => map['path'] as String;
}

extension type Group(Map<String, dynamic> map) {
  int get id => map['id'] as int;
  String get name => map['name'] as String;
  int get suiteID => map['suiteID'] as int;
  int? get parentID => map['parentID'] as int?;
  int? get line => map['line'] as int?;
  int? get column => map['column'] as int?;
  String? get url => map['url'] as String?;
  Metadata get metadata =>
      Metadata(map['metadata'] as Map<String, dynamic>? ?? {});
}

extension type Test(Map<String, dynamic> map) {
  int get id => map['id'] as int;
  String get name => map['name'] as String;
  int get suiteID => map['suiteID'] as int;
  List<int> get groupIDs => (map['groupIDs'] as List).cast<int>();
  int? get line => map['line'] as int?;
  int? get column => map['column'] as int?;
  String? get url => map['url'] as String?;
  Metadata get metadata =>
      Metadata(map['metadata'] as Map<String, dynamic>? ?? {});
}

extension type Metadata(Map<String, dynamic> map) {
  bool get skip => map['skip'] as bool? ?? false;
  String? get skipReason => map['skipReason'] as String?;
  bool get hidden => map['hidden'] as bool? ?? false;
}
