import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../../../core/animation/spatial_motion.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../core/vision/work_surface.dart';
import '../../browser/models/browser_model.dart';
import '../../browser/screens/in_app_browser_sheet.dart';
import '../../documents/documents_screen.dart';
import '../../files/screens/files_screen.dart';
import '../../smartgen/memex_pane.dart';
import '../models/synced_split_controller.dart';

/// Security Control Room Synced Multi-Pane Split View (2, 3, or 4 Splits)
/// Opens inside a bounded visionOS VWorkSurface window (never edge-to-edge full-screen).
class SyncedSplitControlRoom extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(SplitContentKind kind)? onOpenFullSurface;

  const SyncedSplitControlRoom({
    super.key,
    required this.onClose,
    this.onOpenFullSurface,
  });

  @override
  State<SyncedSplitControlRoom> createState() => _SyncedSplitControlRoomState();
}

class _SyncedSplitControlRoomState extends State<SyncedSplitControlRoom> {
  final SyncedSplitController _ctrl = SyncedSplitController.instance;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_rebuild);
    super.dispose();
  }

  void _promptSparseIndexCreation(SplitPaneState pane) {
    showShadDialog(
      context: context,
      builder: (ctx) => ShadDialog(
        title: Text('Add Sparse Tab Index (#1–#10) in ${pane.paneLabel}'),
        description: const Text(
          'Pick any index from #1 to #10. You do not need intermediate tabs (e.g. create #7 without #5 or #6).',
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(10, (i) {
              final idx = i + 1;
              final exists = pane.tabs.containsKey(idx);
              return _SplitPill(
                label: exists ? '#$idx (Active)' : '+ Create #$idx',
                selected: !exists,
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (exists) {
                    _ctrl.selectTabInPane(pane.paneId, idx);
                  } else {
                    _ctrl.createSparseTab(pane.paneId, idx);
                  }
                },
              );
            }),
          ),
        ),
      ),
    );
  }

  void _showLongPressOpenInTabMenu(
    SplitPaneState currentPane,
    String itemName,
    SplitContentKind kind,
  ) {
    showShadDialog(
      context: context,
      builder: (ctx) => ShadDialog(
        title: Text('Open "$itemName" in Split Window Tab'),
        description: const Text(
          'Choose whether the new split tab immediately takes focus or opens in a background tab so you keep your current view.',
        ),
        actions: [
          ShadButton.outline(
            onPressed: () {
              Navigator.of(ctx).pop();
              _ctrl.openItemInNewSplitTab(
                targetPaneId: currentPane.paneId,
                title: itemName,
                kind: kind,
                subtitle: 'Opened in background split tab',
                takeFocus: false,
              );
            },
            child: const Text('Open in Background Tab'),
          ),
          ShadButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _ctrl.openItemInNewSplitTab(
                targetPaneId: currentPane.paneId,
                title: itemName,
                kind: kind,
                subtitle: 'Opened with immediate focus',
                takeFocus: true,
              );
            },
            child: const Text('Open in New Tab (Take Focus)'),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailTabStrip(SplitPaneState pane) {
    final sortedKeys = pane.tabs.keys.toList()..sort();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final idx in sortedKeys)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _ThumbnailTabChip(
                slot: pane.tabs[idx]!,
                isSelected: pane.activeTabIndex == idx,
                onTap: () => _ctrl.selectTabInPane(pane.paneId, idx),
                onRemove: () => _ctrl.removeTab(pane.paneId, idx),
              ),
            ),
          VCircleButton(
            icon: Icons.add_rounded,
            tooltip: 'Add Any Tab Index (#1–#10)',
            size: 28,
            onTap: () => _promptSparseIndexCreation(pane),
          ),
        ],
      ),
    );
  }

  Widget _buildBlankTabChooser(SplitPaneState pane, SplitTabSlot slot) {
    const recentOptions = [
      ('Reuters / Ars News Reader', SplitContentKind.newsApp, 'Live news & media stream'),
      ('In-App Web Browser', SplitContentKind.webBrowser, 'Google Home + AdBlock + Tabs'),
      ('Spatial File Manager', SplitContentKind.fileManager, 'Preview & organize downloaded assets'),
      ('Document Processor', SplitContentKind.docProcessor, 'Inline PDF, CSV, MD & DOCX processor'),
      ('Smart Gen Kanban', SplitContentKind.smartGenBoard, 'AppFlowy board & 3D flip cards'),
      ('Media & Audio Player', SplitContentKind.mediaPlayer, 'Hardware-accelerated playback'),
    ];

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tab #${slot.index} — Choose App, Recent Window, or File/Folder',
            style: VType.callout(weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 210,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.0,
              ),
              itemCount: recentOptions.length,
              itemBuilder: (context, i) {
                final opt = recentOptions[i];
                return SpatialPressable(
                  onTap: () => _ctrl.assignContentToTab(
                    pane.paneId,
                    slot.index,
                    title: opt.$1,
                    kind: opt.$2,
                    subtitle: opt.$3,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: VColors.fillCell,
                      borderRadius: BorderRadius.circular(VRadius.md),
                      border: Border.all(color: VColors.borderLight, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(opt.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout()),
                        const SizedBox(height: 2),
                        Text(opt.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption()),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveEmbeddedSurface(SplitPaneState pane, SplitTabSlot slot) {
    return switch (slot.kind) {
      SplitContentKind.smartGenBoard => ClipRRect(
          borderRadius: BorderRadius.circular(VRadius.md),
          child: SmartGenMemexPane(
            onClose: () => _ctrl.toggleLiveSurface(pane.paneId),
            viewMode: 'boards',
          ),
        ),
      SplitContentKind.fileManager => ClipRRect(
          borderRadius: BorderRadius.circular(VRadius.md),
          child: FilesScreen(
            initialPlace: 'home',
            onClose: () => _ctrl.toggleLiveSurface(pane.paneId),
          ),
        ),
      SplitContentKind.webBrowser => ClipRRect(
          borderRadius: BorderRadius.circular(VRadius.md),
          child: InAppBrowserSheet(
            tabs: BrowserModel.instance.tabs,
            onClose: () => _ctrl.toggleLiveSurface(pane.paneId),
          ),
        ),
      SplitContentKind.docProcessor => ClipRRect(
          borderRadius: BorderRadius.circular(VRadius.md),
          child: DocumentsScreen(
            onClose: () => _ctrl.toggleLiveSurface(pane.paneId),
          ),
        ),
      _ => Center(
          child: Text('Live Stream Active: ${slot.title}', style: VType.callout()),
        ),
    };
  }

  Widget _buildPaneCard(SplitPaneState pane) {
    final slot = pane.activeSlot;
    final supportsLiveEmbed = slot != null &&
        (slot.kind == SplitContentKind.smartGenBoard ||
            slot.kind == SplitContentKind.fileManager ||
            slot.kind == SplitContentKind.webBrowser ||
            slot.kind == SplitContentKind.docProcessor);

    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) {
        _ctrl.dropAssetIntoPane(pane.paneId, details.data);
      },
      builder: (context, candidateData, _) {
        final isDropHover = candidateData.isNotEmpty;
        return Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDropHover ? VColors.fillActive : VColors.fillCell,
            borderRadius: BorderRadius.circular(VRadius.lg),
            border: Border.all(
              color: isDropHover
                  ? VColors.accentBlue
                  : (pane.isSynced ? VColors.accentTeal.withValues(alpha: 0.5) : VColors.borderLight),
              width: isDropHover ? 1.5 : 0.9,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => _ctrl.togglePaneSync(pane.paneId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: pane.isSynced ? VColors.accentTeal.withValues(alpha: 0.22) : VColors.fillRecessed,
                        borderRadius: BorderRadius.circular(VRadius.full),
                      ),
                      child: Text(
                        pane.isSynced ? 'Synced' : 'Unlinked',
                        style: VType.caption(color: VColors.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _buildThumbnailTabStrip(pane)),
                  const SizedBox(width: 6),
                  if (supportsLiveEmbed) ...[
                    _SplitPill(
                      label: pane.liveSurfaceActive ? 'Control View' : 'Live App',
                      selected: pane.liveSurfaceActive,
                      onTap: () => _ctrl.toggleLiveSurface(pane.paneId),
                    ),
                    const SizedBox(width: 6),
                  ],
                  VCircleButton(
                    icon: Icons.remove_rounded,
                    tooltip: 'Minimize Pane',
                    size: 26,
                    onTap: () => setState(() => pane.isMinimized = !pane.isMinimized),
                  ),
                  const SizedBox(width: 4),
                  VCircleButton(
                    icon: Icons.open_in_full_rounded,
                    tooltip: 'Expand/Restore Pane',
                    size: 26,
                    onTap: () => setState(() => pane.isMaximizedInWindow = !pane.isMaximizedInWindow),
                  ),
                ],
              ),
              if (pane.pendingMissingSyncIndex != null)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: VColors.accentBlue.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(VRadius.sm),
                    border: Border.all(color: VColors.accentBlue, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Synced Tab #${pane.pendingMissingSyncIndex} is not in this window yet. Create Tab #${pane.pendingMissingSyncIndex} here?',
                          style: VType.caption(color: VColors.textPrimary),
                        ),
                      ),
                      _SplitPill(
                        label: 'Create #${pane.pendingMissingSyncIndex}',
                        selected: true,
                        onTap: () => _ctrl.createSparseTab(
                          pane.paneId,
                          pane.pendingMissingSyncIndex!,
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => _ctrl.dismissMissingSyncPrompt(pane.paneId),
                        child: const Icon(Icons.close_rounded, size: 15, color: VColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (!pane.isMinimized)
                Expanded(
                  child: slot == null || slot.kind == SplitContentKind.blankChooser
                      ? _buildBlankTabChooser(
                          pane,
                          slot ?? SplitTabSlot(index: pane.activeTabIndex, title: 'Blank', kind: SplitContentKind.blankChooser),
                        )
                      : (pane.liveSurfaceActive && supportsLiveEmbed
                          ? _buildLiveEmbeddedSurface(pane, slot)
                          : Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: VColors.fillRecessed,
                                borderRadius: BorderRadius.circular(VRadius.md),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '[Tab #${slot.index}] ${slot.title}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: VType.headline().copyWith(fontSize: 14.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(pane.paneLabel, style: VType.caption()),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(slot.subtitle, style: VType.footnote()),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final asset in slot.droppedAssets)
                                        LongPressDraggable<String>(
                                          data: asset,
                                          feedback: Material(
                                            color: Colors.transparent,
                                            child: _SplitPill(label: 'Drag: $asset', selected: true),
                                          ),
                                          child: GestureDetector(
                                            onSecondaryTap: () => _showLongPressOpenInTabMenu(
                                              pane,
                                              asset,
                                              SplitContentKind.fileManager,
                                            ),
                                            child: _SplitPill(
                                              label: '$asset (Drag or Tap for New Tab)',
                                              selected: true,
                                              onTap: () => _showLongPressOpenInTabMenu(
                                                pane,
                                                asset,
                                                SplitContentKind.fileManager,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (supportsLiveEmbed && widget.onOpenFullSurface != null) ...[
                                    const Spacer(),
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: _SplitPill(
                                        label: 'Open Embedded ${slot.title} View',
                                        selected: true,
                                        onTap: () => _ctrl.toggleLiveSurface(pane.paneId),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final panes = _ctrl.activePanes;

    return VWorkSurface(
      title: 'Split Control Room',
      onClose: widget.onClose,
      toolbarActions: [
        _SplitPill(
          label: _ctrl.globalSyncEnabled ? 'Sync: ON' : 'Sync: OFF',
          selected: _ctrl.globalSyncEnabled,
          onTap: () => _ctrl.toggleGlobalSync(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cnt in [2, 3, 4]) ...[
                    if (cnt > 2) const SizedBox(width: 6),
                    _SplitPill(
                      label: '$cnt Splits',
                      selected: _ctrl.splitCount == cnt,
                      onTap: () => _ctrl.setSplitCount(cnt),
                    ),
                  ],
                  const SizedBox(width: 10),
                  Text(
                    'Sparse Tabs #1–#10 · Drag assets across coupled windows',
                    style: VType.caption(color: VColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _ctrl.splitCount == 2
                ? Column(
                    children: [
                      Expanded(child: _buildPaneCard(panes[0])),
                      Expanded(child: _buildPaneCard(panes[1])),
                    ],
                  )
                : (_ctrl.splitCount == 3
                    ? Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(child: _buildPaneCard(panes[0])),
                                Expanded(child: _buildPaneCard(panes[1])),
                              ],
                            ),
                          ),
                          Expanded(child: _buildPaneCard(panes[2])),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: _buildPaneCard(panes[0])),
                                Expanded(child: _buildPaneCard(panes[1])),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: _buildPaneCard(panes[2])),
                                Expanded(child: _buildPaneCard(panes[3])),
                              ],
                            ),
                          ),
                        ],
                      )),
          ),
        ],
      ),
    ).animateWindowEntrance(context);
  }
}

class _SplitPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _SplitPill({
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : VColors.fillRecessed,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: selected ? VColors.borderHeavy : VColors.borderLight,
            width: 0.7,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: VType.caption(
            color: selected ? VColors.textPrimary : VColors.textSecondary,
            weight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
      ),
    );
  }
}

class _ThumbnailTabChip extends StatelessWidget {
  final SplitTabSlot slot;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ThumbnailTabChip({
    required this.slot,
    required this.isSelected,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: '#${slot.index} ${slot.title}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? VColors.fillActive : VColors.fillRecessed,
          borderRadius: BorderRadius.circular(VRadius.sm),
          border: Border.all(
            color: isSelected ? VColors.accentBlue : VColors.borderLight,
            width: isSelected ? 1.2 : 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? VColors.accentBlue : VColors.overlayLight,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '#${slot.index}',
                style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 88),
              child: Text(
                slot.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.caption(
                  color: isSelected ? VColors.textPrimary : VColors.textSecondary,
                  weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              child: const Icon(Icons.close_rounded, size: 12, color: VColors.textTertiary),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
