import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';

void main() {
  test('task maps a local proof path without a cloud URL', () {
    final task = Task(
      id: 'desk',
      title: 'Clear desk',
      proofImagePath: '/private/proofs/desk.jpg',
      completed: true,
      completedAt: DateTime(2026, 1, 2, 3, 4),
    );
    final map = task.toMap();
    expect(map['proofImagePath'], '/private/proofs/desk.jpg');
    expect(map.containsKey('proofImageUrl'), isFalse);
    final restored = Task.fromMap(task.id, map);
    expect(restored.proofImagePath, task.proofImagePath);
    expect(restored.completedAt, task.completedAt);
  });
}
