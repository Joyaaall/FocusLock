import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/services/photo_store.dart';

void main() {
  late Directory root;
  setUp(() async => root = await Directory(
          Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
      .createTemp('focus_proofs_'));
  tearDown(() async => root.delete(recursive: true));

  test('a linked proofs directory cannot redirect writes or cleanup outside',
      () async {
    final outside = await Directory('${root.path}/external').create();
    final keep = await File('${outside.path}/keep.jpg').writeAsBytes([7]);
    final linked = '${root.path}/proofs';
    if (Platform.isWindows) {
      final result = await Process.run('cmd', [
        '/c',
        'mklink',
        '/J',
        linked.replaceAll('/', '\\'),
        outside.path.replaceAll('/', '\\')
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout} ${result.stderr}');
    } else {
      await Link(linked).create(outside.path);
    }
    final store = PhotoStore(root);
    await store.deleteProof('$linked/keep.jpg');
    expect(await keep.readAsBytes(), [7]);
    await expectLater(store.saveProof(taskId: 'x', source: keep),
        throwsA(isA<FileSystemException>()));
    expect((await outside.list().toList()).length, 1);
    await Link(linked).delete();
  });

  test('incomplete staged copies cannot be used as saved proofs', () async {
    final store = PhotoStore(root);
    await Directory('${root.path}/proofs').create();
    final staged =
        await File('${root.path}/proofs/task_1_0.jpg.part').writeAsBytes([1]);
    expect(await store.containsProof(staged.path), isFalse);
    expect(
        await store.containsProof('${root.path}/proofs/missing.jpg'), isFalse);
    expect(await store.containsProof(null), isFalse);
  });

  test('missing or empty source leaves no proof data', () async {
    final store = PhotoStore(root);
    await expectLater(
        store.saveProof(taskId: 'x', source: File('${root.path}/missing')),
        throwsA(isA<FileSystemException>()));
    final empty = await File('${root.path}/empty.jpg').writeAsBytes([]);
    await expectLater(store.saveProof(taskId: 'x', source: empty),
        throwsA(isA<FileSystemException>()));
    final dir = Directory('${root.path}/proofs');
    expect(await dir.exists() ? await dir.list().toList() : [], isEmpty);
  });

  test('cleanup never deletes outside or traversed paths', () async {
    final store = PhotoStore(root);
    final outside = await File('${root.path}/outside.jpg').writeAsBytes([9]);
    await Directory('${root.path}/proofs').create();
    await store.deleteProof(outside.path);
    await store.deleteProof('${root.path}/proofs/../outside.jpg');
    await store.deleteProof(null);
    await store.deleteProof('${root.path}/proofs/not-there.jpg');
    expect(await outside.exists(), isTrue);
  });

  test('save failure when proofs path is a file preserves source', () async {
    await File('${root.path}/proofs').writeAsBytes([7]);
    final source = await File('${root.path}/source').writeAsBytes([1]);
    await expectLater(PhotoStore(root).saveProof(taskId: 'x', source: source),
        throwsA(isA<FileSystemException>()));
    expect(await source.readAsBytes(), [1]);
    expect(await File('${root.path}/proofs').readAsBytes(), [7]);
  });

  test('proof is copied persistently with unique sanitized retry filenames',
      () async {
    final source =
        await File('${root.path}/cache.jpg').writeAsBytes([1, 2, 3, 4]);
    final store = PhotoStore(root);
    final first =
        await store.saveProof(taskId: '../../evil\\file', source: source);
    final second =
        await store.saveProof(taskId: '../../evil\\file', source: source);
    await source.delete();
    expect(await first.readAsBytes(), [1, 2, 3, 4]);
    expect(await second.readAsBytes(), [1, 2, 3, 4]);
    expect(first.path, isNot(second.path));
    expect(first.parent.absolute.path,
        Directory('${root.path}/proofs').absolute.path);
    await store.deleteProof(first.path);
    expect(await first.exists(), isFalse);
    expect(await second.exists(), isTrue);
  });
}
