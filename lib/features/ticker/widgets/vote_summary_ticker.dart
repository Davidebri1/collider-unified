import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';

enum VoteTickerLayout { columns, rows }

/// One unique simplified takeaway paired with every model chip whose answer aligns with it.
class VoteSummaryCluster {
  final String summaryText;
  final List<TickerItem> voters;
  final bool isConsensusWinner;
  final bool isStreaming;

  const VoteSummaryCluster({
    required this.summaryText,
    required this.voters,
    required this.isConsensusWinner,
    required this.isStreaming,
  });
}

/// Groups active model responses into 2–3 (max 4) unique sleek one-line actionable
/// takeaways sorted descending by model chip alignment (never emitting numeric vote counts).
class VoteSummaryClusterer {
  static const List<String> _seededTakeaways = [
    'Keep living wallpaper dominant behind minimal optical glass.',
    'Tap any model chip to isolate its full thread until closed.',
    'Use Conversations to chat 1-on-1 without triggering consensus.',
  ];

  static String _cleanSummary(TickerItem item) {
    final s = item.summary.trim();
    if (s.isNotEmpty && s != item.modelDef.desc.trim()) {
      return s.length > 74 ? '${s.substring(0, 71).trim()}…' : s;
    }
    final conv = item.conversation;
    for (var i = conv.length - 1; i >= 0; i--) {
      if (conv[i].sender != 'user' && conv[i].text.trim().isNotEmpty) {
        final raw = conv[i].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final firstSentence = raw.split(RegExp(r'(?<=[.!?])\s+')).first.trim();
        return firstSentence.length > 74 ? '${firstSentence.substring(0, 71).trim()}…' : firstSentence;
      }
    }
    return '';
  }

  static List<TickerItem> ensureClusterReadyItems(
    List<TickerItem> activeItems, {
    required String currentPrompt,
  }) {
    if (activeItems.isEmpty) return const [];
    final allNeedSeed = activeItems.every((it) => _cleanSummary(it).isEmpty);
    if (!allNeedSeed) {
      return [
        for (final it in activeItems)
          it.summary.trim().isNotEmpty
              ? it
              : it.copyWith(summary: _cleanSummary(it).isNotEmpty ? _cleanSummary(it) : it.modelDef.desc),
      ];
    }

    final out = <TickerItem>[];
    final promptText = currentPrompt.trim().isNotEmpty
        ? currentPrompt.trim()
        : 'How should we organize multi-model answers without burying the living spatial background?';
    final now = DateTime.now();

    for (var i = 0; i < activeItems.length; i++) {
      final it = activeItems[i];
      final clusterIdx = i < ((activeItems.length + 1) ~/ 2)
          ? 0
          : (activeItems.length >= 5 && i == activeItems.length - 1 ? 2 : 1);
      final simplified = _seededTakeaways[clusterIdx];
      final seededConv = it.conversation.isNotEmpty
          ? it.conversation
          : [
              TickerMessage(
                id: 'seed_u_${it.modelDef.id}',
                sender: 'user',
                text: promptText,
                timestamp: now.subtract(const Duration(minutes: 2)),
              ),
              TickerMessage(
                id: 'seed_m_${it.modelDef.id}',
                sender: 'model',
                text: '$simplified\n\n(${it.modelDef.label}: ${it.modelDef.desc} Tap any model chip below to switch threads, or reply inline to continue.)',
                timestamp: now.subtract(const Duration(minutes: 1)),
              ),
            ];
      out.add(it.copyWith(
        summary: simplified,
        relativeTime: it.relativeTime.isNotEmpty ? it.relativeTime : 'just now',
        conversation: seededConv,
      ));
    }
    return out;
  }

  static List<VoteSummaryCluster> cluster(
    List<TickerItem> activeItems, {
    required String currentPrompt,
    int maxGroups = 4,
  }) {
    final prepared = ensureClusterReadyItems(activeItems, currentPrompt: currentPrompt);
    if (prepared.isEmpty) return const [];

    final Map<String, List<TickerItem>> buckets = {};
    final Map<String, String> displayByKey = {};

    for (final it in prepared) {
      final text = _cleanSummary(it).isNotEmpty ? _cleanSummary(it) : it.modelDef.desc;
      final norm = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
      final key = norm.length > 72 ? norm.substring(0, 72) : norm;
      buckets.putIfAbsent(key, () => []).add(it);
      displayByKey.putIfAbsent(key, () => text);
    }

    var sortedEntries = buckets.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    if (sortedEntries.length > maxGroups) {
      final head = sortedEntries.take(maxGroups - 1).toList();
      final tailItems = <TickerItem>[
        for (final e in sortedEntries.skip(maxGroups - 1)) ...e.value,
      ];
      final tailSummary = sortedEntries[maxGroups - 1].value.length > 1
          ? displayByKey[sortedEntries[maxGroups - 1].key]!
          : 'Alternate viewpoints across remaining model chips — tap any chip to inspect.';
      sortedEntries = [
        ...head,
        MapEntry('__tail_takeaway', tailItems),
      ];
      displayByKey['__tail_takeaway'] = tailSummary;
    }

    final topCount = sortedEntries.isEmpty ? 0 : sortedEntries.first.value.length;
    return [
      for (var i = 0; i < sortedEntries.length; i++)
        VoteSummaryCluster(
          summaryText: displayByKey[sortedEntries[i].key] ?? '',
          voters: sortedEntries[i].value,
          isConsensusWinner: sortedEntries[i].value.length == topCount && topCount > 0 && i == 0,
          isStreaming: sortedEntries[i].value.any((v) => v.isStreaming),
        ),
    ];
  }
}

/// Open Vote-Counting Summary Ticker:
/// - Unique sleek one-line takeaways float cleanly over open wallpaper (Side-by-Side or Ticker Rows).
/// - Clickable model chips sit directly below each unique takeaway like counting votes (no numeric badges).
/// - Clicking any model chip opens its full ConversationView persistently until closed.
class VoteSummaryTicker extends StatelessWidget {
  final List<TickerItem> activeItems;
  final List<TickerItem> idleItems;
  final ModelCategory activeCategory;
  final List<ModelCategory> categories;
  final String Function(ModelCategory) categoryLabel;
  final ValueChanged<ModelCategory> onSelectCategory;
  final VoteTickerLayout layoutMode;
  final ValueChanged<VoteTickerLayout> onChangeLayout;
  final String? openModelId;
  final ValueChanged<String> onSelectModelChip;
  final ValueChanged<String> onToggleModelActive;
  final String currentPrompt;
  final String consensusRatio;
  final String consensusSummary;
  final bool isConsensusGenerating;
  final VoidCallback onOpenConsensus;
  final bool isMobile;

  const VoteSummaryTicker({
    super.key,
    required this.activeItems,
    required this.idleItems,
    required this.activeCategory,
    required this.categories,
    required this.categoryLabel,
    required this.onSelectCategory,
    required this.layoutMode,
    required this.onChangeLayout,
    required this.openModelId,
    required this.onSelectModelChip,
    required this.onToggleModelActive,
    required this.currentPrompt,
    required this.consensusRatio,
    required this.consensusSummary,
    required this.isConsensusGenerating,
    required this.onOpenConsensus,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final takeaways = VoteSummaryClusterer.cluster(
      activeItems,
      currentPrompt: currentPrompt,
      maxGroups: 4,
    );

    final nonIso = activeItems.where((it) => !it.isIsolated).toList();
    final totalVotes = activeItems.length;
    final poolCount = nonIso.isNotEmpty ? nonIso.length : totalVotes;
    final topVotes = takeaways.isNotEmpty ? takeaways.first.voters.length : 0;
    final topPoolVotes = takeaways.isNotEmpty
        ? takeaways.first.voters.where((v) => !v.isIsolated).length
        : 0;
    final ratioBadge = (consensusRatio.contains('/'))
        ? consensusRatio.replaceAll('Consensus', '').trim()
        : (poolCount > 0 ? '${topPoolVotes > 0 ? topPoolVotes : topVotes}/$poolCount' : '0/0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: isMobile
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VGlass(
                      material: VMaterial.prompt,
                      radius: VRadius.full,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < categories.length; i++) ...[
                              if (i > 0) const SizedBox(width: 2),
                              _CompactPillButton(
                                label: categoryLabel(categories[i]),
                                selected: categories[i] == activeCategory,
                                onTap: () => onSelectCategory(categories[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    VGlass(
                      material: VMaterial.prompt,
                      radius: VRadius.full,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _CompactPillButton(
                            label: isConsensusGenerating ? 'Consensus…' : '$ratioBadge · 3D Map',
                            selected: false,
                            accentColor: VColors.accentCyan,
                            onTap: onOpenConsensus,
                          ),
                          const SizedBox(width: 4),
                          _CompactPillButton(
                            label: layoutMode == VoteTickerLayout.columns ? 'Side-by-Side' : 'Ticker Rows',
                            icon: layoutMode == VoteTickerLayout.columns
                                ? Icons.view_column_rounded
                                : Icons.view_agenda_rounded,
                            selected: true,
                            onTap: () => onChangeLayout(
                              layoutMode == VoteTickerLayout.columns
                                  ? VoteTickerLayout.rows
                                  : VoteTickerLayout.columns,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : VGlass(
                  material: VMaterial.prompt,
                  radius: VRadius.full,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < categories.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          _CompactPillButton(
                            label: categoryLabel(categories[i]),
                            selected: categories[i] == activeCategory,
                            onTap: () => onSelectCategory(categories[i]),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Container(width: 1, height: 16, color: VColors.borderLight),
                        const SizedBox(width: 6),
                        _CompactPillButton(
                          label: isConsensusGenerating ? 'Consensus…' : '$ratioBadge · 3D Map',
                          selected: false,
                          accentColor: VColors.accentCyan,
                          onTap: onOpenConsensus,
                        ),
                        const SizedBox(width: 4),
                        _CompactPillButton(
                          label: layoutMode == VoteTickerLayout.columns ? 'Side-by-Side' : 'Ticker Rows',
                          icon: layoutMode == VoteTickerLayout.columns
                              ? Icons.view_column_rounded
                              : Icons.view_agenda_rounded,
                          selected: true,
                          onTap: () => onChangeLayout(
                            layoutMode == VoteTickerLayout.columns
                                ? VoteTickerLayout.rows
                                : VoteTickerLayout.columns,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 10),
        if (layoutMode == VoteTickerLayout.columns)
          _buildColumnsLayout(context, takeaways)
        else
          _buildRowsLayout(context, takeaways),
        if (idleItems.isNotEmpty) ...[
          const SizedBox(height: 8),
          Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final m in idleItems.take(6))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: VPress(
                        onTap: () => onToggleModelActive(m.modelDef.id),
                        tooltip: 'Add ${m.modelDef.label} model chip',
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0x360F131C),
                            borderRadius: BorderRadius.circular(VRadius.full),
                            border: Border.all(color: const Color(0x28FFFFFF), width: 0.6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: m.modelDef.providerColor.withValues(alpha: 0.65),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '+ ${m.modelDef.short}',
                                style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w500)
                                    .copyWith(fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildColumnsLayout(BuildContext context, List<VoteSummaryCluster> takeaways) {
    if (isMobile) {
      // On 9:16 mobile viewports, stack takeaways vertically inside clear bounds so nothing slices at the right edge.
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 300),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < takeaways.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _VoteSummaryColumn(
                  takeaway: takeaways[i],
                  index: i,
                  openModelId: openModelId,
                  onSelectModelChip: onSelectModelChip,
                  stackedVotes: false,
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 270),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < takeaways.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _VoteSummaryColumn(
                  takeaway: takeaways[i],
                  index: i,
                  openModelId: openModelId,
                  onSelectModelChip: onSelectModelChip,
                  stackedVotes: true,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRowsLayout(BuildContext context, List<VoteSummaryCluster> takeaways) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: isMobile ? 330 : 390),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < takeaways.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _VoteSummaryColumn(
                takeaway: takeaways[i],
                index: i,
                openModelId: openModelId,
                onSelectModelChip: onSelectModelChip,
                stackedVotes: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VoteSummaryColumn extends StatelessWidget {
  final VoteSummaryCluster takeaway;
  final int index;
  final String? openModelId;
  final ValueChanged<String> onSelectModelChip;
  final bool stackedVotes;

  const _VoteSummaryColumn({
    required this.takeaway,
    required this.index,
    required this.openModelId,
    required this.onSelectModelChip,
    required this.stackedVotes,
  });

  static const _accentPalette = [
    Color(0xFF38BDF8),
    Color(0xFFA78BFA),
    Color(0xFF34D399),
    Color(0xFFFBBF24),
  ];

  @override
  Widget build(BuildContext context) {
    final accent = _accentPalette[index % _accentPalette.length];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Sleek 1-Line Simplified Takeaway Header Floating Card (Zero Numeric Vote Badges)
        VGlass(
          material: VMaterial.resting,
          radius: VRadius.md,
          padding: EdgeInsets.fromLTRB(12, stackedVotes ? 10 : 8, 10, stackedVotes ? 10 : 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 16,
                margin: const EdgeInsets.only(top: 2, right: 9),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.55), blurRadius: 6)],
                ),
              ),
              Expanded(
                child: Text(
                  takeaway.isStreaming && takeaway.summaryText.isEmpty
                      ? 'Synthesizing takeaway…'
                      : takeaway.summaryText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VType.callout(color: Colors.white, weight: FontWeight.w600).copyWith(
                    fontSize: 12.6,
                    height: 1.32,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Clipboard.setData(ClipboardData(text: takeaway.summaryText)),
                child: Tooltip(
                  message: 'Copy takeaway',
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.copy_rounded, size: 13, color: Colors.white.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // 2. Model Chips Sitting Directly Below the Unique Takeaway Header ("Counting Votes" Visually)
        if (stackedVotes)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < takeaway.voters.length; i++) ...[
                if (i > 0) const SizedBox(height: 5),
                _ModelVoteChip(
                  item: takeaway.voters[i],
                  isOpen: takeaway.voters[i].modelDef.id == openModelId,
                  onTap: () => onSelectModelChip(takeaway.voters[i].modelDef.id),
                  fullWidth: true,
                ),
              ],
            ],
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final voter in takeaway.voters)
                _ModelVoteChip(
                  item: voter,
                  isOpen: voter.modelDef.id == openModelId,
                  onTap: () => onSelectModelChip(voter.modelDef.id),
                  fullWidth: false,
                ),
            ],
          ),
      ],
    );
  }
}

class _ModelVoteChip extends StatelessWidget {
  final TickerItem item;
  final bool isOpen;
  final VoidCallback onTap;
  final bool fullWidth;

  const _ModelVoteChip({
    required this.item,
    required this.isOpen,
    required this.onTap,
    required this.fullWidth,
  });

  @override
  Widget build(BuildContext context) {
    final c = item.modelDef.providerColor;
    final chip = AnimatedContainer(
      duration: VMotion.fast,
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: fullWidth ? 6.5 : 5),
      decoration: BoxDecoration(
        color: isOpen
            ? Color.alphaBlend(c.withValues(alpha: 0.30), const Color(0xCC121723))
            : const Color(0x88111520),
        borderRadius: BorderRadius.circular(VRadius.full),
        border: Border.all(
          color: isOpen ? c.withValues(alpha: 0.90) : c.withValues(alpha: 0.35),
          width: isOpen ? 1.1 : 0.65,
        ),
        boxShadow: isOpen
            ? [BoxShadow(color: c.withValues(alpha: 0.30), blurRadius: 10)]
            : null,
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c,
              boxShadow: [BoxShadow(color: c.withValues(alpha: 0.70), blurRadius: 5)],
            ),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              item.modelDef.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VType.caption(
                color: Colors.white,
                weight: isOpen ? FontWeight.w700 : FontWeight.w500,
              ).copyWith(fontSize: 11.4),
            ),
          ),
          if (item.isStreaming) ...[
            const SizedBox(width: 6),
            Text(
              '…',
              style: VType.caption(color: c, weight: FontWeight.w700),
            ),
          ],
          if (fullWidth) ...[
            const Spacer(),
            Icon(
              isOpen ? Icons.keyboard_arrow_up_rounded : Icons.chat_bubble_outline_rounded,
              size: 13,
              color: isOpen ? c : Colors.white.withValues(alpha: 0.60),
            ),
          ],
        ],
      ),
    );

    return VPress(
      onTap: onTap,
      tooltip: isOpen ? '${item.modelDef.label} thread open' : 'Open ${item.modelDef.label} conversation',
      child: chip,
    );
  }
}

class _CompactPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color? accentColor;
  final VoidCallback onTap;

  const _CompactPillButton({
    required this.label,
    this.icon,
    required this.selected,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = accentColor ?? Colors.white;
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0x36FFFFFF)
              : (accentColor != null ? accentColor!.withValues(alpha: 0.16) : Colors.transparent),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: selected
                ? const Color(0x4DFFFFFF)
                : (accentColor != null ? accentColor!.withValues(alpha: 0.35) : Colors.transparent),
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: tint),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: VType.caption(
                color: selected || accentColor != null ? Colors.white : VColors.textSecondary,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ).copyWith(fontSize: 11.2),
            ),
          ],
        ),
      ),
    );
  }
}
