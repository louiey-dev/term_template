# UI/UX & Accessibility Review Report (`term_template`)

- **Branch**: `ui_2.0`
- **Review Frameworks**: `design-critique` (Nielsen 10 Heuristics, UX Laws, IA), `accessibility-audit` (WCAG 2.2 AA), `design-elevation` & `design-systems`
- **Scope**: Static code review of all UI components under `lib/` (no runtime/screenshot inspection performed yet)

---

## Executive Summary

전반적으로 `term_template`은 Riverpod + GoRouter 구조와 `LayoutBuilder` 기반의 오버플로우 방어 처리가 잘 잡혀 있습니다. 다만 **시각적 대비(접근성)**, **컴포넌트 상태 일관성**, **오류 피드백(무음 실패)**, **타이포그래피 스케일 및 디자인 토큰 통합** 영역에서 우선 개선이 필요합니다.

| Priority | Category | Count | Key Focus |
| --- | --- | --- | --- |
| **P0 (Critical / Major)** | Accessibility & Usability | 4 | SnackBar 대비 불량, `muted` 저대비, SSH 무음 실패, 타깃 크기 미달 |
| **P1 (Major / Moderate)** | UX & State Consistency | 4 | 테마 선택 UX, 패널 상태 미유지, 위험 동작 보호, 단축키 발견성 |
| **P2 (Polish / System)** | Design Elevation & Tokens | 4 | 9~10px 초소형 폰트, 폰트/입력창 테마 중앙화, 카드 계층, Controller 누수 |

---

## Detailed Findings

### P0 — Must Fix (High Impact)

#### 1. SnackBar 텍스트 대비 실패 및 표시 시간 부족

- **Principle / WCAG**: WCAG 1.4.3 Contrast (Minimum) AA / Heuristic H1 (Visibility of system status)
- **Severity**: **4 (Critical)**
- **Location**: `lib/shared/my_utils.dart` (`showSnackbar`, `showErrorSnackbar`)
- **Issue**:
  - `showSnackbar`는 `backgroundColor: c.primary`를 사용하지만 `content: Text(msg)`에 전경색(`c.primaryForeground`)이 지정되지 않았습니다. 다크 테마에서 밝은 `primary`(#2DD4A8, #FACC15 등) 위에 밝은 기본 텍스트가 렌더링되어 가독성이 심각하게 떨어집니다.
  - `showErrorSnackbar`는 `backgroundColor: c.destructive` 위에 `action.textColor: c.foreground`를 사용하여 Light 테마에서 어두운 빨강(#CC2233) 위 어두운 남색(#1A1A2E)으로 OK 버튼이 거의 보이지 않습니다.
  - 기본 지속 시간(`1000ms` / `2000ms`)이 파일 경로 등 안내 문구를 읽기에 지나치게 짧습니다.
- **Recommendation**:
  - `showSnackbar` 본문에 `style: TextStyle(color: c.primaryForeground)` 적용.
  - `showErrorSnackbar` 본문 및 액션에 `Colors.white` (또는 `AppColors.destructiveForeground` 토큰) 적용.
  - 기본 `durationMs`를 성공 `2500ms`, 오류 `4000ms`로 상향하고 `SnackBarBehavior.floating` 적용 검토.

#### 2. 다수 테마에서 `muted` 텍스트 색상 대비 미달

- **Principle / WCAG**: WCAG 1.4.3 Contrast (Minimum) AA (>= 4.5:1)
- **Severity**: **3 (Major)**
- **Location**: `lib/core/theme/app_theme.dart` (`AppColors.darkBlue`, `green`, `pink`)
- **Issue**:
  - `darkBlue` (`#8888AA` on `#2A2A48`), `green` (`#7CA08A` on `#1C3528`), `pink` (`#A87D98` on `#351F30`)에서 `muted` 색상이 `surface` 배경 대비 4.5:1 기준에 미달합니다(~4.0–4.2:1).
  - 사이드바 설명 텍스트(`9px`)와 섹션 헤더(`10px`)처럼 작은 폰트에 저대비 색상이 결합되어 가독성이 크게 저하됩니다.
- **Recommendation**:
  - 각 다크 테마의 `muted` 명도를 올려 `surface` 배경 기준 최소 4.5:1 이상을 확보합니다.
  - 예: `darkBlue.muted` `#8888AA` -> `#9EA0C4`, `green.muted` `#7CA08A` -> `#92B8A0`, `pink.muted` `#A87D98` -> `#C29BB4`.

#### 3. 터미널 툴바 SSH 버튼 무음 실패 및 과밀 레이아웃

- **Principle / WCAG**: Heuristic H1 (Visibility), H6 (Recognition), H9 (Error recovery) / WCAG 2.5.8 Target Size
- **Severity**: **3 (Major)**
- **Location**: `lib/features/terminal/widgets/log_panel.dart` (`_CredentialsFields`, `_Toolbar`)
- **Issue**:
  - `IP` 또는 `ID`가 비어 있을 때 `SSH` 버튼을 누르면 아무 피드백 없이 무시됩니다(`return;`).
  - `Password` 필드가 UI에 노출되어 있지만 `SSH` 버튼 동작에서 사용되지 않고 표시 토글도 없어 사용자가 혼란을 겪습니다.
  - `_Toolbar`의 `minToolbarW = 900.0` 설정으로 인해 900px 미만 창에서 우측 핵심 액션(Pause, Log Save, Timestamp, Paste Delay)이 숨겨집니다.
- **Recommendation**:
  - `IP` 또는 `ID` 미입력 시 `showErrorSnackbar`로 원인을 안내하거나 버튼을 비활성화하고 툴팁으로 사유를 표시합니다.
  - 입력 필드 높이를 `24px` -> `28px`로 확보하고, SSH 자격 증명 영역은 별도 팝오버(Popup/Dialog) 또는 접기 가능한 칩으로 분리해 툴바 가로 공간 압박을 해소합니다.

#### 4. WCAG 2.2 최소 타깃 크기(24x24px) 미달 및 시맨틱 누락

- **Principle / WCAG**: WCAG 2.5.8 Target Size (Minimum) AA / WCAG 4.1.2 Name, Role, Value
- **Severity**: **3 (Major)**
- **Location**:
  - `lib/features/connection/widgets/connection_bar.dart` (`_CustomBaudRateDialog` 삭제 `Icons.close`: `12px + 4px padding = 16x16px`)
  - `lib/shared/my_panel.dart` (`MyPanelBody` 접기/펼치기 헤더 `InkWell`)
  - `lib/features/connection/widgets/connection_bar.dart` (`_StatusPill`)
- **Recommendation**:
  - 저장된 커스텀 보드레이트 삭제 버튼의 최소 터치 영역을 `24x24px` 이상으로 확대합니다.
  - `MyPanelBody` 접기 헤더에 `Semantics(button: true, expanded: isExpanded, label: title)`을 추가합니다.
  - `_StatusPill`에 `Semantics(liveRegion: true, label: ...)`을 추가해 연결 상태 변경을 보조기술에 전달합니다.

---

### P1 — High Value UX Improvements

#### 5. 7개 테마 순환 버튼 -> 선택 메뉴(PopupMenu) 개선

- **Principle / Law**: Hick's Law / Heuristic H6 (Recognition), H7 (Efficiency)
- **Severity**: **2 (Moderate)**
- **Location**: `lib/features/connection/widgets/connection_bar.dart` (lines 325–333)
- **Issue**: 7개 테마를 단일 버튼 클릭으로 순환해야 하므로 원하는 테마를 찾기 위해 최대 6회 클릭해야 합니다.
- **Recommendation**: `PopupMenuButton<AppThemeMode>`로 변경하여 각 테마의 대표 색상 도트(swatch)와 현재 선택 체크 표시를 함께 제공합니다.

#### 6. 패널 이동 시 `CmGeneralSettingsPanel` 토글 상태 미유지

- **Principle / Rule**: Workspace Rule (패널 이동 후 복귀 시 상태 복원) / Heuristic H4 (Consistency)
- **Severity**: **2 (Moderate)**
- **Location**: `lib/features/panels/common/cm_general_settings.dart`, `lib/shared/my_button.dart`
- **Issue**:
  - `CmGeneralSettingsPanel`의 `Top` `PanelToggleButton`이 로컬 `State`만 사용하여 다른 패널로 이동 후 복귀하면 상태가 초기화됩니다.
  - `PanelToggleButton`에 `didUpdateWidget`이 없어 외부 상태 변경 시 `ValueKey` 없이는 동기화되지 않습니다.
- **Recommendation**: `PanelToggleButton`에 `didUpdateWidget`을 추가하고 `CmGeneralSettingsPanel`의 토글 상태를 Riverpod 프로바이더로 승격합니다.

#### 7. 파괴적/일괄 작업 보호 및 비활성화 사유 안내 부족

- **Principle / Law**: Heuristic H3 (User control & freedom), H5 (Error prevention)
- **Severity**: **2 (Moderate)**
- **Location**:
  - `lib/features/panels/common/cm_cmd_history.dart` (`Clear` 버튼)
  - `lib/features/connection/widgets/connection_bar.dart` (`Connect` 버튼)
- **Issue**:
  - 최근 명령어 `Clear` 클릭 시 확인이나 Undo 없이 즉시 전체 삭제됩니다.
  - 포트 미선택 시 `Connect` 버튼이 비활성화되지만 이유를 알려주는 툴팁이 없습니다.
- **Recommendation**:
  - `Clear` 실행 후 SnackBar에 `Undo` 액션을 제공해 즉시 복구 가능하게 합니다.
  - `Connect` 버튼에 상태별 `Tooltip` (`Select a COM port first` 등)을 추가합니다.

#### 8. 키보드 단축키 발견성 부족

- **Principle / Law**: Heuristic H7 (Flexibility & efficiency), H10 (Help & documentation)
- **Severity**: **2 (Moderate)**
- **Location**: `lib/features/home/home_screen.dart`, `lib/features/connection/widgets/connection_bar.dart`
- **Issue**: `Alt+T`, `Alt+M`, `Alt+1..9`, `Ctrl+F` 단축키가 구현되어 있으나 앱 메뉴나 About 다이얼로그 어디에도 안내가 없습니다.
- **Recommendation**: 앱 메뉴(`_AppMenuButton`)에 `Keyboard Shortcuts` 항목을 추가하거나 `_AboutDialog` 하단에 단축키 치트시트를 배치합니다.

---

### P2 — Design Elevation & System Consistency

#### 9. 초소형 폰트(9px, 10px) 정리 및 타이포그래피 스케일 통일

- **Principle**: Design Elevation (Typography Hierarchy)
- **Location**: `lib/features/home/widgets/menu_sidebar.dart` (`fontSize: 9`), `lib/shared/my_widget.dart`, `lib/core/theme/app_theme.dart`
- **Recommendation**:
  - 최소 폰트 크기를 `11px`로 상향(`9px` 제거, `10px`은 대문자 마이크로 배지에만 제한적 사용).
  - 사이드바 설명: `9px` -> `11px` (`maxLines: 1, overflow: TextOverflow.ellipsis`).
  - 패널 헤더 타이틀: `16px` -> `18px`, `letterSpacing: -0.2`로 계층 강화.

#### 10. 폰트 패밀리 및 `InputDecorationTheme` 중앙화

- **Principle**: Design Systems (Tokenization & Consistency)
- **Location**: `lib/core/theme/app_theme.dart`, `lib/features/panels/common/cm_cmd_history.dart`, `lib/features/terminal/widgets/log_panel.dart`
- **Recommendation**:
  - 하드코딩된 `'Consolas'` / `'Segoe UI'`를 `AppTheme` 상수 및 `fontFamilyFallback` (`['Consolas', 'Menlo', 'monospace']`)으로 통합.
  - `ThemeData.inputDecorationTheme`을 정의해 모든 `TextField`의 배경(`c.surface`), 테두리(`c.border` / `c.primary`), 둥글기(`6px`), 패딩을 일관되게 통일.

#### 11. 카드 표면 계층(Surface Hierarchy) 및 포커스 가시성 강화

- **Principle**: Design Elevation (Perceptual Patterns) / WCAG 2.4.7 Focus Visible
- **Location**: `lib/shared/my_panel.dart`, `lib/core/theme/app_theme.dart`
- **Recommendation**:
  - `PanelBody` 배경을 `c.surface.withValues(alpha: 0.5)` 대신 명확한 카드 표면(`c.card` 또는 `c.surface` + 미묘한 상단 하이라이트/테두리)으로 정돈해 배경(`c.background`)과의 계층 차이를 분명히 합니다.
  - 버튼/입력/접기 헤더의 키보드 포커스 스타일(`focusColor` / `side`)을 `c.primary` 기반으로 명확히 드러나게 합니다.

#### 12. 다이얼로그 `TextEditingController` 미해제 수정

- **Principle**: Code Quality / Memory Hygiene
- **Location**: `lib/features/terminal/widgets/log_panel.dart` (`_PasteDelayBtn._showCustomDelayDialog`)
- **Issue**: 함수 내부에서 생성한 `charCtrl`, `lineCtrl`이 다이얼로그 종료 시 `dispose()`되지 않습니다.
- **Recommendation**: `_CustomBaudRateDialog`처럼 전용 `StatefulWidget`으로 분리해 `dispose()`에서 해제합니다.

---

## Suggested Implementation Phases (on `ui_2.0`)

1. **Phase 1 (P0 — 접근성 & 핵심 결함 수정)**: SnackBar 대비/지속시간, `AppColors.muted` 대비 개선, `InputDecorationTheme` 및 폰트 토큰 중앙화, 타깃 크기/시맨틱 보강, Controller 누수 수정.
2. **Phase 2 (P1 — UX 개선)**: 테마 선택 `PopupMenuButton`, `PanelToggleButton` 상태 유지(`didUpdateWidget` + Riverpod), SSH 버튼 피드백 및 툴바 공간 정리, `Clear` Undo / `Connect` 툴팁 / 단축키 안내 추가.
3. **Phase 3 (P2 — 비주얼 엘리베이션)**: 타이포그래피 스케일(`9px` 제거 등), 카드 표면 계층·여백 정돈, `flutter analyze` 및 위젯 테스트 검증.
