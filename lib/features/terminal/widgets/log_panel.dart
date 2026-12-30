import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:xterm/xterm.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/file_logger_service.dart';
import '../../../shared/my_utils.dart';
import '../../connection/providers/board_console.dart';
import '../../connection/providers/serial_pane_provider.dart';
import '../../panels/common/board_command.dart';
import '../models/terminal_tab.dart';
import '../providers/paste_settings_provider.dart';
import '../providers/terminal_credentials_provider.dart';
import '../providers/terminal_instances.dart';

/// Bottom dock containing one or more terminal panes in a horizontal split view.
class LogPanel extends ConsumerStatefulWidget {
  const LogPanel({super.key});

  @override
  ConsumerState<LogPanel> createState() => _LogPanelState();
}

class _LogPanelState extends ConsumerState<LogPanel> {
  late final MultiSplitViewController _splitController;
  final Map<String, Pty> _ptys = {};
  final Map<String, PtyConsole> _consoles = {};
  final Set<String> _ptyStarted = {};
  final Map<String, Timer> _ptyResizeDebouncers = {};
  late final BoardConsoleRegistry _registry;

  @override
  void initState() {
    super.initState();
    _registry = ref.read(boardConsoleRegistryProvider);
    final tabs = ref.read(terminalTabsNotifierProvider);
    final savedFlexes = TerminalLayoutPersistence.readPaneFlexes();
    _splitController = MultiSplitViewController(
      areas: [
        for (final t in tabs)
          Area(id: t.id, flex: savedFlexes[t.id] ?? 1.0),
      ],
    );
    _splitController.addListener(_onPaneSplitChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensurePtys(tabs);
    });
  }

  @override
  void dispose() {
    _splitController.removeListener(_onPaneSplitChanged);
    _splitController.dispose();
    for (final timer in _ptyResizeDebouncers.values) {
      timer.cancel();
    }
    _ptyResizeDebouncers.clear();
    for (final id in _consoles.keys) {
      _registry.unregister(id);
    }
    for (final pty in _ptys.values) {
      pty.kill();
    }
    super.dispose();
  }

  void _onPaneSplitChanged() {
    final flexes = <String, double>{};
    for (final area in _splitController.areas) {
      final id = area.id?.toString();
      final flex = area.flex;
      if (id != null && flex != null && flex > 0) {
        flexes[id] = flex;
      }
    }
    if (flexes.isNotEmpty) {
      TerminalLayoutPersistence.savePaneFlexes(flexes);
    }
  }

  void _syncAreas(List<TerminalTab> tabs) {
    final existing = {for (final a in _splitController.areas) a.id: a};
    final savedFlexes = TerminalLayoutPersistence.readPaneFlexes();
    _splitController.areas = [
      for (final t in tabs)
        existing[t.id] ?? Area(id: t.id, flex: savedFlexes[t.id] ?? 1.0),
    ];
    _onPaneSplitChanged();
  }

  void _ensurePtys(List<TerminalTab> tabs) {
    for (final tab in tabs) {
      if (tab.type == TerminalTabType.pty && !_ptyStarted.contains(tab.id)) {
        _ptyStarted.add(tab.id);
        _startPty(tab);
      }
    }
  }

  void _onTabsChanged(List<TerminalTab>? prev, List<TerminalTab> next) {
    if (!mounted) return;
    if (prev != null) {
      final nextIds = next.map((t) => t.id).toSet();
      final removedTabs = prev.where((t) => !nextIds.contains(t.id)).toList();
      for (final tab in removedTabs) {
        final id = tab.id;
        _ptys[id]?.kill();
        _ptys.remove(id);
        _consoles[id]?.markClosed();
        _consoles.remove(id);
        _registry.unregister(id);
        _ptyStarted.remove(id);
        _ptyResizeDebouncers.remove(id)?.cancel();
        if (tab.type == TerminalTabType.serial) {
          ref.read(serialPaneNotifierProvider(id).notifier).disconnect();
          ref.invalidate(serialPaneNotifierProvider(id));
        }
        SerialPaneNotifier.deletePersistedConfig(id);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          tab.controller.dispose();
          tab.focusNode.dispose();
        });
      }
    }
    _syncAreas(next);
    _ensurePtys(next);
  }

  void _startPty(TerminalTab tab) {
    if (!mounted) return;
    try {
      final pty = Pty.start(
        _shell,
        arguments: _shellArgs,
        columns: tab.terminal.viewWidth,
        rows: tab.terminal.viewHeight,
        environment: {...Platform.environment, 'TERM': 'xterm-256color'},
      );
      _ptys[tab.id] = pty;
      final console = PtyConsole(id: tab.id, pty: pty);
      _consoles[tab.id] = console;
      _registry.register(console);

      pty.output
          .cast<List<int>>()
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen((data) {
            console.feed(data);
            if (!ref.read(terminalPausedProvider)) {
              tab.terminal.write(data);
              ref.read(fileLoggerNotifierProvider.notifier).log(data);
            }
          });

      pty.exitCode.then((code) {
        console.markClosed();
        tab.terminal.write('\r\n[Process exited with code $code]\r\n');
      });

      tab.terminal.onOutput = (data) {
        try {
          pty.write(const Utf8Encoder().convert(data));
        } catch (_) {}
      };

      tab.terminal.onResize = (w, h, pw, ph) {
        _ptyResizeDebouncers[tab.id]?.cancel();
        _ptyResizeDebouncers[tab.id] = Timer(
          const Duration(milliseconds: 100),
          () {
            try {
              pty.resize(h, w);
            } catch (_) {}
          },
        );
      };
    } catch (e) {
      tab.terminal.write('Failed to start PTY shell: $e\r\n');
    }
  }

  String get _shell => Platform.isWindows
      ? ref.read(ptyShellProvider).executable
      : (Platform.environment['SHELL'] ?? 'bash');

  List<String> get _shellArgs =>
      Platform.isWindows ? ref.read(ptyShellProvider).arguments : [];

  TerminalTab? _findTab(List<TerminalTab> tabs, Object? id) {
    for (final t in tabs) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tabs = ref.watch(terminalTabsNotifierProvider);
    final activeTabId = ref.watch(activeTabIdProvider) ?? tabs.firstOrNull?.id;
    ref.listen<List<TerminalTab>>(terminalTabsNotifierProvider, _onTabsChanged);

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH = constraints.maxHeight;
          if (maxH <= 0) return const SizedBox.shrink();

          if (maxH <= 32) {
            return ClipRect(
              child: SizedBox(
                height: maxH,
                child: _Toolbar(
                  isPaused: ref.watch(terminalPausedProvider),
                  onPause: () {
                    final notifier = ref.read(terminalPausedProvider.notifier);
                    notifier.state = !notifier.state;
                  },
                ),
              ),
            );
          }

          return ClipRect(
            child: Column(
              children: [
                _Toolbar(
                  isPaused: ref.watch(terminalPausedProvider),
                  onPause: () {
                    final notifier = ref.read(terminalPausedProvider.notifier);
                    notifier.state = !notifier.state;
                  },
                ),
                Expanded(
                  child: MultiSplitViewTheme(
                    data: MultiSplitViewThemeData(
                      dividerThickness: 4,
                      dividerPainter: DividerPainters.background(
                        color: c.border,
                        highlightedColor: c.primary,
                      ),
                    ),
                    child: MultiSplitView(
                      axis: Axis.horizontal,
                      controller: _splitController,
                      builder: (context, area) {
                        final tab = _findTab(tabs, area.id);
                        if (tab == null) return const SizedBox.shrink();
                        final isSerial = tab.type == TerminalTabType.serial;
                        return _TerminalPane(
                          tab: tab,
                          canClose: tabs.length > 1,
                          isActive: tab.id == activeTabId,
                          onActivate: () {
                            ref
                                .read(activeTabIdProvider.notifier)
                                .setActive(tab.id);
                            if (isSerial) {
                              ref
                                      .read(serialActiveTabIdProvider.notifier)
                                      .state =
                                  tab.id;
                            }
                            tab.focusNode.requestFocus();
                          },
                          onClose: () => ref
                              .read(terminalTabsNotifierProvider.notifier)
                              .removeTab(tab.id),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TerminalPane extends ConsumerStatefulWidget {
  const _TerminalPane({
    required this.tab,
    required this.canClose,
    required this.isActive,
    required this.onActivate,
    required this.onClose,
  });

  final TerminalTab tab;
  final bool canClose;
  final bool isActive;
  final VoidCallback? onActivate;
  final VoidCallback onClose;

  @override
  ConsumerState<_TerminalPane> createState() => _TerminalPaneState();
}

class _TerminalPaneState extends ConsumerState<_TerminalPane> {
  bool _showSearch = false;
  bool _isExporting = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final List<TerminalHighlight> _highlights = [];
  List<({int y, int start, int end})> _matches = const [];
  int _matchIdx = -1;

  @override
  void dispose() {
    _clearHighlights();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _clearHighlights() {
    for (final h in _highlights) {
      h.dispose();
    }
    _highlights.clear();
    _matches = const [];
    _matchIdx = -1;
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (_showSearch) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      } else {
        _clearHighlights();
        widget.tab.controller.clearSelection();
        widget.tab.focusNode.requestFocus();
      }
    });
  }

  void _runSearch(String query, AppColors c) {
    _clearHighlights();
    final q = query.toLowerCase();
    if (q.isEmpty) {
      setState(() {});
      return;
    }
    final buf = widget.tab.terminal.buffer;
    final found = <({int y, int start, int end})>[];
    for (var y = 0; y < buf.lines.length; y++) {
      final lineText = buf.lines[y].getText().toLowerCase();
      var start = 0;
      while (true) {
        final idx = lineText.indexOf(q, start);
        if (idx == -1) break;
        found.add((y: y, start: idx, end: idx + q.length));
        start = idx + q.length;
      }
    }
    for (var i = 0; i < found.length; i++) {
      final m = found[i];
      final line = buf.lines[m.y];
      _highlights.add(
        widget.tab.controller.highlight(
          p1: line.createAnchor(m.start),
          p2: line.createAnchor(m.end),
          color: c.warning.withValues(alpha: 0.45),
        ),
      );
    }
    setState(() {
      _matches = found;
      _matchIdx = found.isEmpty ? -1 : found.length - 1;
    });
    if (_matchIdx >= 0) _selectCurrentMatch();
  }

  void _stepMatch(int delta) {
    if (_matches.isEmpty) return;
    setState(() {
      _matchIdx = (_matchIdx + delta) % _matches.length;
      if (_matchIdx < 0) _matchIdx += _matches.length;
    });
    _selectCurrentMatch();
  }

  void _selectCurrentMatch() {
    if (_matchIdx < 0 || _matchIdx >= _matches.length) return;
    final m = _matches[_matchIdx];
    final buf = widget.tab.terminal.buffer;
    if (m.y >= buf.lines.length) return;
    final line = buf.lines[m.y];
    widget.tab.controller.setSelection(
      line.createAnchor(m.start),
      line.createAnchor(m.end),
    );
  }

  Future<void> _exportScrollback() async {
    if (_isExporting) return;
    _isExporting = true;
    try {
      final buf = widget.tab.terminal.buffer;
      final lines = <String>[
        for (var i = 0; i < buf.lines.length; i++)
          buf.lines[i].getText().trimRight(),
      ];
      while (lines.isNotEmpty && lines.last.isEmpty) {
        lines.removeLast();
      }
      final content = lines.join('\n');
      final defaultName =
          '${widget.tab.label.toLowerCase().replaceAll(' ', '_')}_scrollback.txt';
      final path = await FilePicker.saveFile(
        dialogTitle: 'Export Terminal Scrollback',
        fileName: defaultName,
        type: FileType.custom,
        allowedExtensions: const ['txt', 'log'],
        lockParentWindow: true,
      );
      if (path == null) return;
      await File(path).writeAsString(content);
      if (mounted) {
        m.showSnackbar(context, 'Exported scrollback to $path');
      }
    } catch (e) {
      if (mounted) {
        m.showErrorSnackbar(context, 'Export failed: $e');
      }
    } finally {
      _isExporting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tab = widget.tab;
    final isSerial = tab.type == TerminalTabType.serial;
    final icon = isSerial ? Icons.usb_outlined : Icons.terminal;

    SerialStatus? status;
    String port = '';
    if (isSerial) {
      final state = ref.watch(serialPaneNotifierProvider(tab.id));
      status = state.status;
      port = state.config.port;
    }

    final headerColor = widget.isActive ? c.surface : c.sidebar;
    final labelColor = widget.isActive ? c.primary : c.foreground;

    final header = Container(
      height: 28,
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: headerColor,
        border: Border(
          bottom: BorderSide(
            color: widget.isActive ? c.primary : c.border,
            width: widget.isActive ? 1.5 : 1,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          const minHeaderW = 200.0;
          final effectiveW = maxW < minHeaderW ? minHeaderW : maxW;

          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: effectiveW,
              maxWidth: effectiveW,
              minHeight: 28,
              maxHeight: 28,
              child: SizedBox(
                width: effectiveW,
                height: 28,
                child: Row(
                  children: [
                    if (status != null) ...[
                      _StatusDot(status: status),
                      const SizedBox(width: 6),
                    ],
                    Icon(icon, size: 12, color: c.muted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: labelColor,
                        ),
                      ),
                    ),
                    if (port.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          port,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontFamily: 'Consolas',
                            fontWeight: FontWeight.w600,
                            color: c.primary,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    _MiniBtn(
                      icon: Icons.search,
                      tooltip: 'Search (Ctrl+F)',
                      color: _showSearch ? c.primary : c.muted,
                      onTap: _toggleSearch,
                    ),
                    _MiniBtn(
                      icon: Icons.download_outlined,
                      tooltip: 'Export scrollback',
                      color: c.muted,
                      onTap: _exportScrollback,
                    ),
                    _MiniBtn(
                      icon: Icons.delete_outline,
                      tooltip: 'Clear',
                      color: c.muted,
                      onTap: () {
                        _clearHighlights();
                        tab.terminal.buffer.clear();
                        tab.terminal.buffer.setCursor(0, 0);
                        tab.controller.clearSelection();
                      },
                    ),
                    if (widget.canClose)
                      _MiniBtn(
                        icon: Icons.close,
                        tooltip: 'Close',
                        color: c.muted,
                        onTap: widget.onClose,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _toggleSearch,
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => widget.onActivate?.call(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxH = constraints.maxHeight;
            if (maxH <= 0) return const SizedBox.shrink();

            if (maxH <= 28) {
              return ClipRect(
                child: SizedBox(height: maxH, child: header),
              );
            }
            return ClipRect(
              child: Column(
                children: [
                  header,
                  if (_showSearch && maxH > 64)
                    Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.sidebar,
                        border: Border(bottom: BorderSide(color: c.border)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search, size: 13, color: c.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _searchFocus,
                              style: TextStyle(
                                fontSize: 11,
                                fontFamily: 'Consolas',
                                color: c.foreground,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Find in scrollback...',
                                hintStyle: TextStyle(
                                  fontSize: 11,
                                  color: c.muted,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (v) => _runSearch(v, c),
                              onSubmitted: (_) => _stepMatch(1),
                            ),
                          ),
                          Text(
                            _matches.isEmpty
                                ? '0/0'
                                : '${_matchIdx + 1}/${_matches.length}',
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: 'Consolas',
                              color: c.muted,
                            ),
                          ),
                          _MiniBtn(
                            icon: Icons.keyboard_arrow_up,
                            tooltip: 'Previous match',
                            color: c.muted,
                            onTap: () => _stepMatch(-1),
                          ),
                          _MiniBtn(
                            icon: Icons.keyboard_arrow_down,
                            tooltip: 'Next match',
                            color: c.muted,
                            onTap: () => _stepMatch(1),
                          ),
                          _MiniBtn(
                            icon: Icons.close,
                            tooltip: 'Close search',
                            color: c.muted,
                            onTap: _toggleSearch,
                          ),
                        ],
                      ),
                    ),
                  // Terminal View
                  Expanded(
                    child: ClipRect(
                      child: TerminalView(
                        tab.terminal,
                        controller: tab.controller,
                        focusNode: tab.focusNode,
                        theme: buildTerminalTheme(
                          c,
                          Theme.of(context).brightness,
                        ),
                        backgroundOpacity: 0.0,
                        padding: const EdgeInsets.all(8),
                        onSecondaryTapDown: (d, o) => _handleRightClick(tab),
                        hardwareKeyboardOnly: true,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _handleRightClick(TerminalTab tab) async {
    final selection = tab.controller.selection;
    if (selection != null) {
      final text = tab.terminal.buffer.getText(selection);
      tab.controller.clearSelection();
      await Clipboard.setData(ClipboardData(text: text));
    } else {
      final data = await Clipboard.getData('text/plain');
      if (data?.text != null) await tab.terminal.paste(data!.text!);
    }
  }
}

class _Toolbar extends ConsumerWidget {
  const _Toolbar({required this.isPaused, required this.onPause});

  final bool isPaused;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final logState = ref.watch(fileLoggerNotifierProvider);
    final logNotifier = ref.read(fileLoggerNotifierProvider.notifier);
    final tabsNotifier = ref.read(terminalTabsNotifierProvider.notifier);
    final isFolded = ref.watch(terminalFoldedProvider);
    final foldNotifier = ref.read(terminalFoldedProvider.notifier);
    final isMainFolded = ref.watch(mainPanelFoldedProvider);
    final mainFoldNotifier = ref.read(mainPanelFoldedProvider.notifier);

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          const minToolbarW = 520.0;
          final effectiveW = maxW < minToolbarW ? minToolbarW : maxW;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: effectiveW,
              height: 32,
              child: Row(
                  children: [
                    // Vertical Fold / Unfold Toggle
                    _MiniBtn(
                      icon: isFolded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      tooltip: isFolded
                          ? 'Expand Terminal (Alt+T)'
                          : 'Fold Terminal (Alt+T)',
                      color: isFolded ? c.primary : c.muted,
                      onTap: () => foldNotifier.state = !isFolded,
                    ),
                    // Maximize Terminal / Fold Main Panel Toggle
                    _MiniBtn(
                      icon: isMainFolded
                          ? Icons.close_fullscreen
                          : Icons.open_in_full,
                      tooltip: isMainFolded
                          ? 'Restore Main Panel (Alt+M)'
                          : 'Fold Main Panel (Alt+M)',
                      color: isMainFolded ? c.primary : c.muted,
                      onTap: () => mainFoldNotifier.state = !isMainFolded,
                    ),
                    const SizedBox(width: 4),
                    // Terminal Title (clickable to expand when folded)
                    InkWell(
                      onTap: isFolded ? () => foldNotifier.state = false : null,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.terminal,
                              size: 13,
                              color: isFolded ? c.muted : c.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'TERMINAL',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                color: isFolded ? c.muted : c.foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      tooltip: 'New Terminal Pane',
                      color: c.card,
                      icon: Icon(Icons.add, size: 16, color: c.muted),
                      iconSize: 16,
                      padding: EdgeInsets.zero,
                      onSelected: (val) => switch (val) {
                        'serial' => tabsNotifier.addSerial(),
                        _ => tabsNotifier.addPty(),
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'serial',
                          child: Row(
                            children: [
                              Icon(Icons.usb, size: 14, color: c.muted),
                              const SizedBox(width: 8),
                              Text(
                                'New Serial',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.foreground,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'pty',
                          child: Row(
                            children: [
                              Icon(Icons.terminal, size: 14, color: c.muted),
                              const SizedBox(width: 8),
                              Text(
                                'New PTY',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.foreground,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const _SshQuickConnectBtn(),
                    const SizedBox(width: 8),
                    // Pause / Resume
                    _MiniBtn(
                      icon: isPaused ? Icons.play_arrow : Icons.pause,
                      tooltip: isPaused ? 'Resume' : 'Pause',
                      color: isPaused ? c.primary : c.muted,
                      onTap: onPause,
                    ),
                    // Save to file
                    _MiniBtn(
                      icon: logState.isLogging
                          ? Icons.stop
                          : Icons.save_outlined,
                      tooltip: logState.isLogging
                          ? (logState.filePath != null
                                ? 'Stop logging (${logState.filePath})'
                                : 'Stop logging')
                          : 'Save to file',
                      color: logState.isLogging ? c.destructive : c.muted,
                      onTap: () async {
                        if (logNotifier.isBusy) return;
                        final isLogging = ref
                            .read(fileLoggerNotifierProvider)
                            .isLogging;
                        try {
                          if (isLogging) {
                            final savedPath = ref
                                .read(fileLoggerNotifierProvider)
                                .filePath;
                            await logNotifier.stopLogging();
                            if (!context.mounted) return;
                            m.showSnackbar(
                              context,
                              savedPath != null
                                  ? 'Log saved to $savedPath'
                                  : 'Stopped logging',
                            );
                          } else {
                            final started = await logNotifier.startLogging();
                            if (!context.mounted) return;
                            if (started) {
                              final path = ref
                                  .read(fileLoggerNotifierProvider)
                                  .filePath;
                              m.showSnackbar(
                                context,
                                path != null
                                    ? 'Logging to $path'
                                    : 'Started logging',
                              );
                            }
                          }
                        } catch (e) {
                          if (!context.mounted) return;
                          m.showErrorSnackbar(context, 'Log save failed: $e');
                        }
                      },
                    ),
                    // Timestamp toggle
                    _MiniBtn(
                      icon: Icons.schedule,
                      tooltip: 'Timestamp each line',
                      color: logState.timestampEnabled ? c.primary : c.muted,
                      onTap: () =>
                          logNotifier.setTimestamp(!logState.timestampEnabled),
                    ),
                    const SizedBox(width: 4),
                    // Paste delay settings
                    const _PasteDelayBtn(),
                  ],
                ),
              ),
            );
        },
      ),
    );
  }
}

class _PasteDelayBtn extends ConsumerWidget {
  const _PasteDelayBtn();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pasteSettings = ref.watch(pasteSettingsNotifierProvider);
    final pasteNotifier = ref.read(pasteSettingsNotifierProvider.notifier);

    return PopupMenuButton<String>(
      tooltip: pasteSettings.label,
      color: c.card,
      icon: Icon(
        Icons.speed,
        size: 16,
        color: pasteSettings.hasDelay ? c.primary : c.muted,
      ),
      iconSize: 16,
      padding: EdgeInsets.zero,
      onSelected: (val) {
        switch (val) {
          case 'off':
            pasteNotifier.setPreset(0, 0);
            break;
          case 'fast':
            pasteNotifier.setPreset(5, 0);
            break;
          case 'medium':
            pasteNotifier.setPreset(10, 0);
            break;
          case 'slow':
            pasteNotifier.setPreset(20, 100);
            break;
          case 'custom':
            _showCustomDelayDialog(context, ref);
            break;
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          height: 28,
          child: Text(
            'PASTE DELAY SETTINGS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: c.muted,
            ),
          ),
        ),
        const PopupMenuDivider(height: 4),
        PopupMenuItem(
          value: 'off',
          child: _presetRow(c, 'Off (0 ms)', !pasteSettings.hasDelay),
        ),
        PopupMenuItem(
          value: 'fast',
          child: _presetRow(
            c,
            'Fast (5 ms / char)',
            pasteSettings.charDelayMs == 5 && pasteSettings.lineDelayMs == 0,
          ),
        ),
        PopupMenuItem(
          value: 'medium',
          child: _presetRow(
            c,
            'Medium (10 ms / char)',
            pasteSettings.charDelayMs == 10 && pasteSettings.lineDelayMs == 0,
          ),
        ),
        PopupMenuItem(
          value: 'slow',
          child: _presetRow(
            c,
            'Slow (20 ms / char, 100 ms / line)',
            pasteSettings.charDelayMs == 20 && pasteSettings.lineDelayMs == 100,
          ),
        ),
        const PopupMenuDivider(height: 4),
        PopupMenuItem(
          value: 'custom',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 14, color: c.muted),
              const SizedBox(width: 8),
              Text(
                'Custom Delay...',
                style: TextStyle(fontSize: 12, color: c.foreground),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _presetRow(AppColors c, String label, bool isSelected) {
    return Row(
      children: [
        Icon(
          isSelected ? Icons.check : Icons.circle_outlined,
          size: 14,
          color: isSelected ? c.primary : c.muted,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isSelected ? c.primary : c.foreground,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  void _showCustomDelayDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (_) => const _CustomPasteDelayDialog(),
    );
  }
}

class _CustomPasteDelayDialog extends ConsumerStatefulWidget {
  const _CustomPasteDelayDialog();

  @override
  ConsumerState<_CustomPasteDelayDialog> createState() =>
      _CustomPasteDelayDialogState();
}

class _CustomPasteDelayDialogState
    extends ConsumerState<_CustomPasteDelayDialog> {
  late final TextEditingController _charCtrl;
  late final TextEditingController _lineCtrl;

  @override
  void initState() {
    super.initState();
    final current = ref.read(pasteSettingsNotifierProvider);
    _charCtrl = TextEditingController(text: current.charDelayMs.toString());
    _lineCtrl = TextEditingController(text: current.lineDelayMs.toString());
  }

  @override
  void dispose() {
    _charCtrl.dispose();
    _lineCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final charMs = int.tryParse(_charCtrl.text.trim()) ?? 0;
    final lineMs = int.tryParse(_lineCtrl.text.trim()) ?? 0;
    ref
        .read(pasteSettingsNotifierProvider.notifier)
        .setPreset(charMs, lineMs);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.border),
      ),
      title: Text(
        'Custom Terminal Paste Delay',
        style: TextStyle(
          fontSize: 15,
          color: c.foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add delay when pasting text to prevent serial receiver buffer overflow.',
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _charCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTheme.monoTextStyle(fontSize: 13, color: c.foreground),
              decoration: const InputDecoration(
                labelText: 'Char Delay (ms)',
                hintText: 'e.g. 10',
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lineCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTheme.monoTextStyle(fontSize: 13, color: c.foreground),
              decoration: const InputDecoration(
                labelText: 'Line Delay (ms)',
                hintText: 'e.g. 100',
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: c.muted)),
        ),
        ElevatedButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});
  final SerialStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (status) {
      SerialStatus.connected => c.success,
      SerialStatus.connecting => c.warning,
      SerialStatus.disconnected => c.muted.withValues(alpha: 0.5),
    };
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _MiniBtn extends StatelessWidget {
  const _MiniBtn({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(icon, size: 16, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _SshQuickConnectBtn extends ConsumerWidget {
  const _SshQuickConnectBtn();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final creds = ref.watch(terminalCredentialsNotifierProvider);
    final hasTarget = creds.ip.trim().isNotEmpty && creds.id.trim().isNotEmpty;
    final label = hasTarget ? 'SSH: ${creds.id.trim()}@${creds.ip.trim()}' : 'SSH';

    return Tooltip(
      message: hasTarget
          ? 'SSH Quick Connect (${creds.id.trim()}@${creds.ip.trim()})'
          : 'Configure & launch SSH command',
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: SizedBox(
          height: 24,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              backgroundColor: c.surface,
              foregroundColor: hasTarget ? c.primary : c.muted,
              side: BorderSide(
                color: hasTarget ? c.primary.withValues(alpha: 0.5) : c.border,
              ),
              textStyle: AppTheme.monoTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            icon: const Icon(Icons.lan_outlined, size: 12),
            label: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => const _SshConnectDialog(),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SshConnectDialog extends ConsumerStatefulWidget {
  const _SshConnectDialog();

  @override
  ConsumerState<_SshConnectDialog> createState() => _SshConnectDialogState();
}

class _SshConnectDialogState extends ConsumerState<_SshConnectDialog> {
  late final TextEditingController _ipController;
  late final TextEditingController _idController;
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(terminalCredentialsNotifierProvider);
    _ipController = TextEditingController(text: initial.ip);
    _idController = TextEditingController(text: initial.id);
    _passwordController = TextEditingController(text: initial.password);
  }

  @override
  void dispose() {
    _ipController.dispose();
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _connect() {
    final ip = _ipController.text.trim();
    final id = _idController.text.trim();
    if (ip.isEmpty || id.isEmpty) {
      setState(() {
        _error = 'Both IP address and User ID are required to run SSH.';
      });
      return;
    }
    Navigator.of(context).pop();
    sendBoardCommand(ref, context, 'ssh $id@$ip');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.border),
      ),
      title: Row(
        children: [
          Icon(Icons.lan_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Text(
            'SSH Quick Connect',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: c.foreground,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _ipController,
                autofocus: true,
                style: AppTheme.monoTextStyle(
                  fontSize: 13,
                  color: c.foreground,
                ),
                decoration: const InputDecoration(
                  labelText: 'IP Address / Host',
                  hintText: 'e.g. 192.168.0.10',
                ),
                onChanged: (val) {
                  if (_error != null) setState(() => _error = null);
                  ref
                      .read(terminalCredentialsNotifierProvider.notifier)
                      .updateIp(val);
                },
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _idController,
                style: AppTheme.monoTextStyle(
                  fontSize: 13,
                  color: c.foreground,
                ),
                decoration: const InputDecoration(
                  labelText: 'User ID',
                  hintText: 'e.g. root',
                ),
                onChanged: (val) {
                  if (_error != null) setState(() => _error = null);
                  ref
                      .read(terminalCredentialsNotifierProvider.notifier)
                      .updateId(val);
                },
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                style: AppTheme.monoTextStyle(
                  fontSize: 13,
                  color: c.foreground,
                ),
                decoration: InputDecoration(
                  labelText: 'Password (optional reference)',
                  hintText: 'Saved locally for quick copy',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _obscurePassword
                            ? 'Show password'
                            : 'Hide password',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 16,
                          color: c.muted,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy password',
                        icon: Icon(Icons.copy, size: 15, color: c.muted),
                        onPressed: () async {
                          final pw = _passwordController.text;
                          if (pw.isEmpty) return;
                          await Clipboard.setData(ClipboardData(text: pw));
                          if (context.mounted) {
                            m.showSnackbar(
                              context,
                              'Password copied to clipboard',
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                onChanged: (val) => ref
                    .read(terminalCredentialsNotifierProvider.notifier)
                    .updatePassword(val),
                onSubmitted: (_) => _connect(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 12, color: c.destructive),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: c.muted)),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.terminal, size: 14),
          label: const Text('Run SSH'),
          onPressed: _connect,
        ),
      ],
    );
  }
}
