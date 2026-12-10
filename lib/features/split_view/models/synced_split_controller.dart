import 'package:flutter/foundation.dart';

enum SplitContentKind {
  blankChooser,
  newsApp,
  webBrowser,
  fileManager,
  docProcessor,
  smartGenBoard,
  mediaPlayer,
}

/// Represents a single indexed tab slot (1..10) inside a Split Pane.
/// Sparse-indexed: a pane can hold any subset of slots 1..10 (e.g. {1, 2, 4, 7}).
class SplitTabSlot {
  final int index; // 1..10
  String title;
  SplitContentKind kind;
  String subtitle;
  String? payloadUrlOrPath;
  List<String> droppedAssets;

  SplitTabSlot({
    required this.index,
    required this.title,
    required this.kind,
    this.subtitle = '',
    this.payloadUrlOrPath,
    List<String>? droppedAssets,
  }) : droppedAssets = droppedAssets ?? [];
}

/// Represents one split pane in the 2-split, 3-split, or 4-split control room.
class SplitPaneState {
  final String paneId;
  String paneLabel;
  bool isSynced;
  bool isMinimized;
  bool isMaximizedInWindow;
  bool liveSurfaceActive;
  int activeTabIndex;
  int? pendingMissingSyncIndex;

  /// Sparse map of tab index (1..10) -> SplitTabSlot
  final Map<int, SplitTabSlot> tabs;

  SplitPaneState({
    required this.paneId,
    required this.paneLabel,
    this.isSynced = true,
    this.isMinimized = false,
    this.isMaximizedInWindow = false,
    this.liveSurfaceActive = false,
    this.activeTabIndex = 1,
    this.pendingMissingSyncIndex,
    Map<int, SplitTabSlot>? initialTabs,
  }) : tabs = initialTabs ?? {};

  SplitTabSlot? get activeSlot => tabs[activeTabIndex];
}

/// System-level Synced Multi-Pane Split View Controller (2, 3, or 4 splits; sparse tabs 1..10).
class SyncedSplitController extends ChangeNotifier {
  static final SyncedSplitController instance = SyncedSplitController._internal();
  factory SyncedSplitController() => instance;

  int _splitCount = 2;
  bool _globalSyncEnabled = true;
  late final List<SplitPaneState> _panes;

  SyncedSplitController._internal() {
    _panes = [
      SplitPaneState(
        paneId: 'pane_1',
        paneLabel: 'Top Window (News & Feeds)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'Reuters Wire',
            kind: SplitContentKind.newsApp,
            subtitle: 'Breaking global market & tech wire',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Ars Technica',
            kind: SplitContentKind.newsApp,
            subtitle: 'Synced #2: Drag article assets directly into Bottom Window #2',
            droppedAssets: ['Spatial_Shader_Brief_4K.png', 'VisionOS_Window_Spec.pdf'],
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Hacker News',
            kind: SplitContentKind.newsApp,
            subtitle: 'Top engineering discussions & repositories',
          ),
          4: SplitTabSlot(
            index: 4,
            title: 'Bloomberg',
            kind: SplitContentKind.newsApp,
            subtitle: 'AI infrastructure & semiconductor wire',
          ),
        },
      ),
      SplitPaneState(
        paneId: 'pane_2',
        paneLabel: 'Bottom Window (Files, Browser & Docs)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'Google Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'https://www.google.com (Content Blocker Active)',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Asset Vault & Preview',
            kind: SplitContentKind.fileManager,
            subtitle: 'Synced #2: Receives & previews assets from Top #2',
            droppedAssets: ['observatory_4k.jpg', 'Collider_PRD_5.xlsx'],
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Document Processor',
            kind: SplitContentKind.docProcessor,
            subtitle: 'Inline PDF, CSV, MD & DOCX empirical document processor',
          ),
          4: SplitTabSlot(
            index: 4,
            title: 'Research Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'https://docs.flutter.dev',
          ),
          5: SplitTabSlot(
            index: 5,
            title: 'Downloads Directory',
            kind: SplitContentKind.fileManager,
            subtitle: '/workspace/downloads',
          ),
          6: SplitTabSlot(
            index: 6,
            title: 'Smart Gen Kanban',
            kind: SplitContentKind.smartGenBoard,
            subtitle: 'AppFlowy Kanban board & 3D 180° flip cards',
          ),
          7: SplitTabSlot(
            index: 7,
            title: 'Security Archive #7',
            kind: SplitContentKind.fileManager,
            subtitle: 'Click #7 to test non-invasive Missing-Tab Sync Prompt in Top Window',
          ),
        },
      ),
      SplitPaneState(
        paneId: 'pane_3',
        paneLabel: 'Pane 3 (Control Room)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'Smart Gen Board',
            kind: SplitContentKind.smartGenBoard,
            subtitle: 'Kanban, Maps & Notebook counterpart',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Spec Doc Viewer',
            kind: SplitContentKind.docProcessor,
            subtitle: 'Synced #2: Live spec viewer',
          ),
          6: SplitTabSlot(
            index: 6,
            title: 'Sparse Tab #6',
            kind: SplitContentKind.webBrowser,
            subtitle: 'Sparse index #6 (no #3, #4, #5 required)',
          ),
        },
      ),
      SplitPaneState(
        paneId: 'pane_4',
        paneLabel: 'Pane 4 (Telemetry & Media)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          2: SplitTabSlot(
            index: 2,
            title: 'Media & Audio Monitor',
            kind: SplitContentKind.mediaPlayer,
            subtitle: 'Synced #2: Ambient playback & stream monitor',
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Single Sparse Tab #3',
            kind: SplitContentKind.fileManager,
            subtitle: 'Sparse indexing (#3 without #1 or #2)',
          ),
        },
      ),
    ];
  }

  int get splitCount => _splitCount;
  bool get globalSyncEnabled => _globalSyncEnabled;
  List<SplitPaneState> get activePanes => _panes.take(_splitCount).toList();

  void setSplitCount(int count) {
    _splitCount = count.clamp(2, 4);
    notifyListeners();
  }

  void toggleGlobalSync([bool? value]) {
    _globalSyncEnabled = value ?? !_globalSyncEnabled;
    for (final p in _panes) {
      p.isSynced = _globalSyncEnabled;
    }
    notifyListeners();
  }

  void togglePaneSync(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.isSynced = !pane.isSynced;
    notifyListeners();
  }

  void toggleLiveSurface(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.liveSurfaceActive = !pane.liveSurfaceActive;
    notifyListeners();
  }

  void selectTabInPane(String sourcePaneId, int tabIndex) {
    final source = _panes.firstWhere((p) => p.paneId == sourcePaneId);
    source.activeTabIndex = tabIndex;
    source.pendingMissingSyncIndex = null;

    if (_globalSyncEnabled && source.isSynced) {
      for (final other in activePanes) {
        if (other.paneId == sourcePaneId || !other.isSynced) continue;
        if (other.tabs.containsKey(tabIndex)) {
          other.activeTabIndex = tabIndex;
          other.pendingMissingSyncIndex = null;
        } else {
          other.pendingMissingSyncIndex = tabIndex;
        }
      }
    }
    notifyListeners();
  }

  void createSparseTab(
    String paneId,
    int tabIndex, {
    String? title,
    SplitContentKind initialKind = SplitContentKind.blankChooser,
    String subtitle = 'Choose an app, recent window, file, or folder',
    bool takeFocus = true,
  }) {
    if (tabIndex < 1 || tabIndex > 10) return;
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.tabs[tabIndex] = SplitTabSlot(
      index: tabIndex,
      title: title ?? 'Tab #$tabIndex (Blank)',
      kind: initialKind,
      subtitle: subtitle,
    );
    pane.pendingMissingSyncIndex = null;
    if (takeFocus) {
      pane.activeTabIndex = tabIndex;
    }
    notifyListeners();
  }

  void dismissMissingSyncPrompt(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.pendingMissingSyncIndex = null;
    notifyListeners();
  }

  void assignContentToTab(
    String paneId,
    int tabIndex, {
    required String title,
    required SplitContentKind kind,
    required String subtitle,
  }) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    final slot = pane.tabs[tabIndex];
    if (slot != null) {
      slot.title = title;
      slot.kind = kind;
      slot.subtitle = subtitle;
      notifyListeners();
    }
  }

  void renameTab(String paneId, int tabIndex, String newTitle) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    final slot = pane.tabs[tabIndex];
    if (slot != null && newTitle.trim().isNotEmpty) {
      slot.title = newTitle.trim();
      notifyListeners();
    }
  }

  void removeTab(String paneId, int tabIndex) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    if (pane.tabs.length <= 1) return;
    pane.tabs.remove(tabIndex);
    if (!pane.tabs.containsKey(pane.activeTabIndex)) {
      pane.activeTabIndex = pane.tabs.keys.first;
    }
    notifyListeners();
  }

  void dropAssetIntoPane(String targetPaneId, String assetName) {
    final pane = _panes.firstWhere((p) => p.paneId == targetPaneId);
    final slot = pane.activeSlot;
    if (slot != null && !slot.droppedAssets.contains(assetName)) {
      slot.droppedAssets.insert(0, assetName);
      notifyListeners();
    }
  }

  void openItemInNewSplitTab({
    required String targetPaneId,
    required String title,
    required SplitContentKind kind,
    required String subtitle,
    required bool takeFocus,
  }) {
    final pane = _panes.firstWhere((p) => p.paneId == targetPaneId);
    int chosenIndex = 1;
    for (int i = 1; i <= 10; i++) {
      if (!pane.tabs.containsKey(i)) {
        chosenIndex = i;
        break;
      }
    }
    createSparseTab(
      targetPaneId,
      chosenIndex,
      title: title,
      initialKind: kind,
      subtitle: subtitle,
      takeFocus: takeFocus,
    );
  }
}
