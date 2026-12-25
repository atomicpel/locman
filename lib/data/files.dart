import 'dart:convert';
import 'dart:io';

/// Файлы приложения в его закрытой папке. Запись атомарная: временный файл + переименование.
class Files {
  Files(this.root);

  final String root;

  File file(String name) => File('$root/$name');

  Future<String?> readText(String name) async {
    final f = file(name);
    try {
      return await f.exists() ? await f.readAsString() : null;
    } catch (_) {
      return null;
    }
  }

  /// Испорченный или пропавший файл читается из копии прошлой записи (.bak).
  Future<Map<String, dynamic>?> readJson(String name) async =>
      _decode(await readText(name)) ?? _decode(await readText('$name.bak'));

  Map<String, dynamic>? _decode(String? text) {
    if (text == null) return null;
    try {
      final v = jsonDecode(text);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  final Map<String, Future<void>> _queue = {};

  /// Записи одного файла идут строго по очереди: временный файл у них общий.
  Future<void> writeText(String name, String text) {
    final next = (_queue[name] ?? Future<void>.value()).then((_) => _write(name, text));
    _queue[name] = next.catchError((_) {});
    return next;
  }

  Future<void> _write(String name, String text) async {
    final f = file(name);
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    // В копию идёт только целый JSON, чтобы мусор не затёр хорошую копию.
    if (name.endsWith('.json') && _decode(await readText(name)) != null) {
      await f.copy('${f.path}.bak');
    }
    await tmp.rename(f.path);
  }

  Future<void> writeJson(String name, Object value) => writeText(name, jsonEncode(value));

  Future<void> delete(String name) async {
    for (final f in [file(name), file('$name.bak')]) {
      if (await f.exists()) await f.delete();
    }
  }
}
