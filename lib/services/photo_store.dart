import 'dart:io';

/// Owns persistent copies of camera/cache files, never the originals.
class PhotoStore {
  final Directory root;
  PhotoStore(this.root);

  Directory get _proofs => Directory('${root.path}/proofs');
  static int _sequence = 0;

  String _normalized(String path) {
    final value = File(path).absolute.uri.normalizePath().toFilePath();
    return Platform.isWindows ? value.toLowerCase() : value;
  }

  Future<bool> _safeDirectory() async {
    if (await FileSystemEntity.type(_proofs.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      return false;
    }
    final canonicalRoot = await root.resolveSymbolicLinks();
    final canonicalProofs = await _proofs.resolveSymbolicLinks();
    return _normalized(canonicalProofs) == _normalized('$canonicalRoot/proofs');
  }

  /// True only for a nonempty regular file directly inside our own proofs
  /// directory. Reject links and traversal, including links to external data.
  Future<bool> containsProof(String? path) async {
    if (path == null ||
        path.isEmpty ||
        path.endsWith('.part') ||
        !await _safeDirectory()) {
      return false;
    }
    final file = File(path);
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return false;
    }
    final canonicalParent = await file.parent.resolveSymbolicLinks();
    if (_normalized(canonicalParent) !=
        _normalized(await _proofs.resolveSymbolicLinks())) {
      return false;
    }
    return await file.length() > 0;
  }

  Future<File> saveProof({required String taskId, required File source}) async {
    if (await source.length() == 0) {
      throw FileSystemException('Proof source is empty', source.path);
    }
    await _proofs.create(recursive: true);
    if (!await _safeDirectory()) {
      throw FileSystemException(
          'Proof directory must not be a symbolic link', _proofs.path);
    }
    var safeId = taskId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (safeId.isEmpty) safeId = 'task';
    if (safeId.length > 64) safeId = safeId.substring(0, 64);
    final name =
        '${safeId}_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}.jpg';
    final staged = File('${_proofs.path}/$name.part');
    final destination = File('${_proofs.path}/$name');
    try {
      await source.copy(staged.path);
      if (await staged.length() == 0) {
        throw FileSystemException('Proof copy is empty', staged.path);
      }
      final handle = await staged.open(mode: FileMode.append);
      try {
        await handle.flush();
      } finally {
        await handle.close();
      }
      return await staged.rename(destination.path);
    } catch (_) {
      try {
        if (await staged.exists()) await staged.delete();
      } catch (_) {
        // Preserve the copy error; a later manual cleanup can remove .part.
      }
      rethrow;
    }
  }

  Future<void> deleteProof(String? path) async {
    if (!await containsProof(path)) return;
    await File(path!).delete();
  }
}
