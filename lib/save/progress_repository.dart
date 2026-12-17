import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'save_data.dart';

/// Onde o texto do save fica guardado. No app é o shared_preferences
/// (localStorage no navegador); nos testes, um mapa na memória.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<bool> write(String key, String value);
  Future<bool> remove(String key);
}

class SharedPrefsStore implements KeyValueStore {
  SharedPrefsStore(this._prefs);

  static Future<SharedPrefsStore> create() async =>
      SharedPrefsStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  @override
  Future<String?> read(String key) async => _prefs.getString(key);

  @override
  Future<bool> write(String key, String value) => _prefs.setString(key, value);

  @override
  Future<bool> remove(String key) => _prefs.remove(key);
}

class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? initial]) : values = {...?initial};

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<bool> write(String key, String value) async {
    values[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;
}

enum LoadSource { fresh, primary, backup, newerVersion }

class LoadResult {
  const LoadResult(this.data, this.source);

  final SaveData data;
  final LoadSource source;

  /// Um save de uma versão mais nova do jogo: não sobrescrevemos para não
  /// apagar o progresso que essa versão gravou.
  bool get readOnly => source == LoadSource.newerVersion;
}

/// Migrações de uma versão para a seguinte: `migrations[n]` leva um save da
/// versão n para a n + 1. Nunca apague uma migração.
final Map<int, Map<String, Object?> Function(Map<String, Object?>)> migrations = {};

/// Lê e grava o progresso. Antes de gravar, o save atual é copiado para a
/// chave de backup; na leitura, se o principal estiver corrompido, o backup
/// é usado.
class ProgressRepository {
  ProgressRepository(this._store);

  static const String primaryKey = 'rainbowtile.save';
  static const String backupKey = 'rainbowtile.save.bak';

  final KeyValueStore _store;
  bool _readOnly = false;

  Future<LoadResult> load() async {
    var sawNewer = false;
    for (final entry in [(primaryKey, LoadSource.primary), (backupKey, LoadSource.backup)]) {
      final raw = await _store.read(entry.$1);
      if (raw == null) continue;
      final parsed = decode(raw);
      if (parsed == _Decoded.newer) {
        sawNewer = true;
        break;
      }
      if (parsed is SaveData) return LoadResult(parsed, entry.$2);
    }
    if (sawNewer) {
      _readOnly = true;
      return const LoadResult(SaveData(), LoadSource.newerVersion);
    }
    return const LoadResult(SaveData(), LoadSource.fresh);
  }

  /// Grava o save. Retorna false se não gravou (save de versão mais nova ou
  /// erro do armazenamento).
  Future<bool> save(SaveData data) async {
    if (_readOnly) return false;
    try {
      final current = await _store.read(primaryKey);
      if (current != null && decode(current) is SaveData) {
        await _store.write(backupKey, current);
      }
      return await _store.write(primaryKey, jsonEncode(data.toJson()));
    } catch (_) {
      return false;
    }
  }

  Future<void> clear() async {
    if (_readOnly) return;
    await _store.remove(primaryKey);
    await _store.remove(backupKey);
  }

  /// Interpreta o texto de um save: devolve [SaveData], [_Decoded.newer] para
  /// um save de versão futura, ou null se estiver corrompido.
  static Object? decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, Object?>) return null;
      final v = json['version'];
      var version = v is num ? v.toInt() : 1; // sem campo = primeiro formato
      if (version > SaveData.currentVersion) return _Decoded.newer;
      var data = json;
      while (version < SaveData.currentVersion) {
        final step = migrations[version];
        if (step == null) return null;
        data = step(data);
        version++;
        data['version'] = version;
      }
      return SaveData.fromJson(data);
    } catch (_) {
      return null;
    }
  }
}

enum _Decoded { newer }

/// Exposto só para os testes reconhecerem um save de versão mais nova.
bool isNewerVersion(Object? decoded) => decoded == _Decoded.newer;
