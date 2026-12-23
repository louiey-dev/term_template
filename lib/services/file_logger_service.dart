import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;

import '../core/app_info_provider.dart';

/// State for the file logging service.
class FileLoggerState {
  const FileLoggerState({
    this.isLogging = false,
    this.timestampEnabled = true,
    this.filePath,
  });

  final bool isLogging;
  final bool timestampEnabled;
  final String? filePath;

  static const _unset = Object();

  FileLoggerState copyWith({
    bool? isLogging,
    bool? timestampEnabled,
    Object? filePath = _unset,
  }) {
    return FileLoggerState(
      isLogging: isLogging ?? this.isLogging,
      timestampEnabled: timestampEnabled ?? this.timestampEnabled,
      filePath: identical(filePath, _unset) ? this.filePath : filePath as String?,
    );
  }
}

/// Global provider for [FileLoggerNotifier].
final fileLoggerNotifierProvider =
    NotifierProvider<FileLoggerNotifier, FileLoggerState>(
      FileLoggerNotifier.new,
    );

/// Streams terminal output into timestamped log files.
class FileLoggerNotifier extends Notifier<FileLoggerState> {
  static const _boxName = 'app_settings';
  static const _timestampKey = 'terminal_log_timestamp';

  IOSink? _sink;
  String _buffer = '';
  bool _needsTimestamp = true;
  bool _isBusy = false;
  bool _disposed = false;

  /// Whether a start or stop operation is currently in progress.
  bool get isBusy => _isBusy;

  static final _ansiEscape = RegExp(r'\x1b\[[0-?]*[ -/]*[@-~]');
  static final _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

  @override
  FileLoggerState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _closeSink();
    });
    var timestampEnabled = true;
    if (Hive.isBoxOpen(_boxName)) {
      final raw = Hive.box<String>(_boxName).get(_timestampKey);
      if (raw != null) {
        timestampEnabled = raw == 'true';
      }
    }
    return FileLoggerState(timestampEnabled: timestampEnabled);
  }

  /// Prompts the user to select a folder and starts logging terminal traffic.
  Future<bool> startLogging({
    String? directoryPath,
    Future<String?> Function()? directoryPicker,
  }) async {
    if (_isBusy || state.isLogging || _sink != null) return false;
    _isBusy = true;
    try {
      final dir =
          directoryPath ??
          await (directoryPicker != null
              ? directoryPicker()
              : FilePicker.getDirectoryPath(
                  dialogTitle: 'Select folder to save log',
                  initialDirectory: _desktopPath(),
                  lockParentWindow: true,
                ));
      if (_disposed || dir == null || dir.isEmpty) return false;

      final now = DateTime.now();
      final ts =
          '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}'
          '_${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final filePath = p.join(dir, '${kProjName}_$ts.txt');
      final file = File(filePath);
      final sink = file.openWrite(mode: FileMode.append);
      sink.done.catchError((_) {});
      _sink = sink;
      _buffer = '';
      _needsTimestamp = true;
      state = state.copyWith(isLogging: true, filePath: filePath);
      return true;
    } finally {
      _isBusy = false;
    }
  }

  /// Stops logging and closes the active file sink.
  Future<void> stopLogging() async {
    if (_isBusy) return;
    if (_sink == null && !state.isLogging) return;
    _isBusy = true;
    try {
      if (_sink != null && _buffer.isNotEmpty) {
        final sanitized = _sanitize(_buffer);
        _buffer = '';
        if (sanitized.isNotEmpty) _write(sanitized);
      }
      await _closeSink();
    } finally {
      _buffer = '';
      _needsTimestamp = true;
      if (!_disposed) {
        state = state.copyWith(isLogging: false, filePath: null);
      }
      _isBusy = false;
    }
  }

  Future<void> _closeSink() async {
    final sink = _sink;
    _sink = null;
    if (sink == null) return;
    try {
      await sink.flush();
    } catch (_) {}
    try {
      await sink.close();
    } catch (_) {}
  }

  String? _desktopPath() {
    final home = Platform.isWindows
        ? Platform.environment['USERPROFILE']
        : Platform.environment['HOME'];
    if (home == null) return null;
    final desktop = Directory(p.join(home, 'Desktop'));
    return desktop.existsSync() ? desktop.path : home;
  }

  /// Toggles timestamp prepending on each log line.
  void setTimestamp(bool enabled) {
    state = state.copyWith(timestampEnabled: enabled);
    if (Hive.isBoxOpen(_boxName)) {
      Hive.box<String>(_boxName).put(_timestampKey, enabled.toString());
    }
  }

  /// Writes output data into the log file after stripping escape characters.
  void log(String data) {
    if (_sink == null) return;
    _buffer += data;

    // Strip complete ANSI sequences.
    _buffer = _buffer.replaceAll(_ansiEscape, '');

    // Hold back incomplete escape sequences at the tail.
    final escIdx = _buffer.lastIndexOf('\x1b');
    String safe = _buffer;

    if (escIdx != -1) {
      if (_buffer.length - escIdx > 32) {
        safe = _buffer;
        _buffer = '';
      } else {
        safe = _buffer.substring(0, escIdx);
        _buffer = _buffer.substring(escIdx);
      }
    } else {
      _buffer = '';
    }

    if (safe.isNotEmpty) {
      safe = _sanitize(safe);
      if (safe.isNotEmpty) _write(safe);
    }
  }

  String _sanitize(String data) => data
      .replaceAll('\r', '')
      .replaceAll(_controlChars, '')
      .replaceAll('\uFFFD', '');

  void _write(String data) {
    final sink = _sink;
    if (sink == null) return;
    try {
      if (!state.timestampEnabled) {
        sink.write(data);
        if (data.endsWith('\n')) {
          _needsTimestamp = true;
        } else if (data.isNotEmpty) {
          _needsTimestamp = false;
        }
        return;
      }

      final prefix = '[${DateTime.now().toLocal()}] ';
      var out = data;
      if (_needsTimestamp) {
        out = '$prefix$out';
        _needsTimestamp = false;
      }
      out = out.replaceAll('\n', '\n$prefix');
      if (data.endsWith('\n')) {
        if (out.endsWith(prefix)) {
          out = out.substring(0, out.length - prefix.length);
        }
        _needsTimestamp = true;
      }
      sink.write(out);
    } catch (_) {}
  }
}
