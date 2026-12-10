import 'package:material_ui/material_ui.dart';
import '../../../core/animation/spatial_motion.dart';
import '../../../core/vision/vision_kit.dart';
import '../smartgen_store.dart';
import 'smartgen_tokens.dart' show VCardHues;

/// Non-invasive notification pill shown in ANY active view when Smart Gen auto-generates
/// or updates an item from conversation or triggers a deadline notice.
/// Clicking the pill opens [InlineCardPreviewPane] directly inside the user's current view.
class SmartGenGlobalNoticeOverlay extends StatelessWidget {
  final SmartGenStore store;
  final ValueChanged<SgCard> onInspectCardInline;
  final VoidCallback onOpenSmartGenWorkspace;

  const SmartGenGlobalNoticeOverlay({
    super.key,
    required this.store,
    required this.onInspectCardInline,
    required this.onOpenSmartGenWorkspace,
  });

  @override
  Widget build(BuildContext context) {
    final notices = store.activeToasts;
    if (notices.isEmpty) return const SizedBox.shrink();
    final latest = notices.first;
    final card = store.findCardById(latest.cardId);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: SpatialPressable(
        onTap: () {
          if (card != null) {
            onInspectCardInline(card);
          } else {
            onOpenSmartGenWorkspace();
          }
        },
        child: VGlass(
          material: VMaterial.elevated,
          radius: VRadius.full,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: latest.isOverdueRedAlert ? VColors.accentRed : VColors.accentTeal,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  latest.message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w500).copyWith(fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Preview',
                style: VType.caption(color: VColors.accentTeal, weight: FontWeight.w700).copyWith(fontSize: 11.5),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => store.dismissToast(latest.id),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: VColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ).animateWindowEntrance(context),
    );
  }
}

/// Inline Card Preview Component that opens directly inside the user's current screen
/// when a Smart Gen notification is clicked, without leaving the active view.
class InlineCardPreviewPane extends StatefulWidget {
  final SgCard card;
  final SmartGenStore store;
  final VoidCallback onClose;
  final VoidCallback onOpenInSmartGen;

  const InlineCardPreviewPane({
    super.key,
    required this.card,
    required this.store,
    required this.onClose,
    required this.onOpenInSmartGen,
  });

  @override
  State<InlineCardPreviewPane> createState() => _InlineCardPreviewPaneState();
}

class _InlineCardPreviewPaneState extends State<InlineCardPreviewPane> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subCtrl;
  bool _showBackNotes = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.card.title);
    _subCtrl = TextEditingController(text: widget.card.subtitle);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final hue = VCardHues.byId(c.color);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: VGlass(
        material: VMaterial.modal,
        radius: VRadius.card,
        padding: EdgeInsets.zero,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: hue.surfaceGradient(opacity: 0.24),
            borderRadius: BorderRadius.circular(VRadius.card),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: VColors.fillActive,
                      borderRadius: BorderRadius.circular(VRadius.full),
                    ),
                    child: Text(
                      c.type,
                      style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w700),
                    ),
                  ),
                  if (c.urgent) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: VColors.accentRed.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(VRadius.full),
                      ),
                      child: Text(
                        'Urgent',
                        style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const Spacer(),
                  VCircleButton(
                    icon: Icons.flip_rounded,
                    size: 28,
                    tooltip: 'Flip Card Back Notes',
                    onTap: () => setState(() => _showBackNotes = !_showBackNotes),
                  ),
                  const SizedBox(width: 6),
                  VCircleButton(
                    icon: Icons.close_rounded,
                    size: 28,
                    tooltip: 'Dismiss Preview',
                    onTap: widget.onClose,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!_showBackNotes) ...[
                TextField(
                  controller: _titleCtrl,
                  onChanged: (val) {
                    c.title = val;
                    widget.store.updateCardInPlace(c);
                  },
                  style: VType.headline(color: VColors.textPrimary, weight: FontWeight.w700).copyWith(fontSize: 15),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _subCtrl,
                  maxLines: 3,
                  onChanged: (val) {
                    c.subtitle = val;
                    widget.store.updateCardInPlace(c);
                  },
                  style: VType.footnote(color: VColors.textSecondary).copyWith(fontSize: 13),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                  ),
                ),
                if (c.notebookRows.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: VColors.fillRecessed,
                      borderRadius: BorderRadius.circular(VRadius.sm),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final row in c.notebookRows.take(4))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              '• $row',
                              style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w400).copyWith(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ] else ...[
                Text(
                  'Private Back-of-Card Notes',
                  style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w600).copyWith(fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  c.privateNotes.isEmpty ? 'No back notes recorded yet.' : c.privateNotes,
                  style: VType.body(color: VColors.textPrimary).copyWith(fontSize: 13),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    c.dueDate.isEmpty ? c.column : '${c.column} · Due ${c.dueDate}',
                    style: VType.caption(color: VColors.textSecondary),
                  ),
                  SpatialPressable(
                    onTap: widget.onOpenInSmartGen,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: VColors.accentBlue,
                        borderRadius: BorderRadius.circular(VRadius.full),
                      ),
                      child: Text(
                        'Open in Smart Gen',
                        style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600).copyWith(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ).animateWindowEntrance(context),
    );
  }
}
