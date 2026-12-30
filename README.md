# term_template

template sample project for new app
This template support UART/TERMINAL features via riverpod with custom widgets

## Getting Started

- Creates new flutter project folder
- Copy template files into yours
- Add PanelGroup/PanelEntry for new panels
- Implement panel UI with desired features

![main screen](term_template.png)

1. Add a New Panel
   - Create your panel widget under `lib/features/panels/<your_feature>/<your_panel>.dart` using `MyPanel` and `MyPanelBody` from `../../shared/my_panel.dart`.
   - Register the panel in `lib/features/panels/panel_registry.dart`:

     ```dart
     panelRegistry['my_custom_panel'] = () => const MyCustomPanel();
     panelGroups.add(
       const PanelGroup(
         title: 'MY FEATURE',
         icon: Icons.developer_board,
         items: [
           PanelEntry(
             id: 'my_custom_panel',
             label: 'Custom Controls',
             description: 'Controls for target board',
             icon: Icons.tune,
           ),
         ],
       ),
     );
     ```

2. Send Board Commands
   - Use `sendBoardCommand(ref, context, 'my_cmd\r')` to send commands over the active serial or PTY connection without managing low-level streams.

3. Config application settings at `app_info_provider.dart`
   - define app name and project name

      ```dart
      /// Central application display name used across window titles, UI headers, and dialogs.
      const kAppName = 'Term Template';

      /// used for Hive appdata config store
      const kProjName = 'term_template';
      ```

## History

- 2026.11.03
  - add `app_info_provider.dart`
  - hive store current baudrate and restore when re-open app
  - add custom baudrate input feature
  - add pink theme
- 2026.11.06
  - Main panel window is foldable
- 2026.11.11
  - add Widgets sub panel which explains shared widgets
  - add yellow/grey theme
  - store TERMINAL status to HIVE and restore
- 2026.11.12
  - multi serial port open issue fixed
    - refer .agents\doc\serial_stability_patch.md
  - SDK v0.1.0 -> v0.1.1
- 2026.11.13
  - optimize code
  - add
    - COM Port Persistence per Pane
    - Full Serial Framing & Flow Control option
    - Configurable Windows PTY Shell
    - Terminal Search & Scrollback Export
  - v0.1.1 -> v0.2.0
- 2026.11.20
  - MyPanelBody is foldable
  - Main panel window aligned to TOP, it was center
  - v0.2.0 -> v0.2.1
- 2026.12.23
  - log save button bug fix
- 2026.12.29
  - Windows installer script 추가, inno setup
- 2026.12.30
  - UI improved
    - ssh menu
    - theme menu
    - 2 more theme added
    - v0.2.2
  - add warm light theme
    - v0.2.3
