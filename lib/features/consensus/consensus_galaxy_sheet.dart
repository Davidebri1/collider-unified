import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/ticker_item.dart';

class ConsensusVoteModelEntry {
  final String modelId;
  final String label;
  final Color color;
  final String summary;
  final int explicitChains;
  final int implicitChains;
  final bool isExcluded;

  const ConsensusVoteModelEntry({
    required this.modelId,
    required this.label,
    required this.color,
    required this.summary,
    this.explicitChains = 2,
    this.implicitChains = 1,
    this.isExcluded = false,
  });

  int get maxChainDepth => explicitChains + implicitChains;

  factory ConsensusVoteModelEntry.fromTickerItem(TickerItem item, {int? chains}) {
    final text = item.summary.trim().isNotEmpty ? item.summary.trim() : item.modelDef.desc;
    final total = (chains ?? math.max(2, (text.length ~/ 28).clamp(2, 6)));
    final exp = math.max(1, (total * 2) ~/ 3);
    final imp = math.max(1, total - exp);
    return ConsensusVoteModelEntry(
      modelId: item.modelDef.id,
      label: item.modelDef.label,
      color: item.modelDef.providerColor,
      summary: text,
      explicitChains: exp,
      implicitChains: imp,
      isExcluded: item.isIsolated,
    );
  }
}

class ConsensusSummaryResult {
  final int consensusMemberCount;
  final int totalResponses;
  final String ratioLabel;
  final String consensusSummaryVerbatim;
  final Map<String, String> individualSummaries;
  final Map<String, int> sentimentCounts;

  const ConsensusSummaryResult({
    required this.consensusMemberCount,
    required this.totalResponses,
    required this.ratioLabel,
    required this.consensusSummaryVerbatim,
    required this.individualSummaries,
    required this.sentimentCounts,
  });

  static ConsensusSummaryResult evaluate(List<ConsensusVoteModelEntry> eligibleModels) {
    if (eligibleModels.isEmpty) {
      return const ConsensusSummaryResult(
        consensusMemberCount: 0,
        totalResponses: 0,
        ratioLabel: '0/0',
        consensusSummaryVerbatim: 'No active responses in consensus pool.',
        individualSummaries: {},
        sentimentCounts: {},
      );
    }

    final Map<String, int> counts = {};
    final Map<String, String> perModel = {};
    for (final m in eligibleModels) {
      final summary = m.summary.trim();
      perModel[m.label] = summary;
      counts[summary] = (counts[summary] ?? 0) + 1;
    }

    String winningSummary = eligibleModels.first.summary.trim();
    int maxCount = 0;
    counts.forEach((summary, count) {
      if (count > maxCount) {
        maxCount = count;
        winningSummary = summary;
      }
    });

    return ConsensusSummaryResult(
      consensusMemberCount: maxCount,
      totalResponses: eligibleModels.length,
      ratioLabel: '$maxCount/${eligibleModels.length}',
      consensusSummaryVerbatim: winningSummary,
      individualSummaries: perModel,
      sentimentCounts: counts,
    );
  }
}

class LogicalChainRow {
  final String sourceName;
  final String sentimentSummary;
  final int explicitChains;
  final int implicitChains;
  final int maxChainLength;
  final bool isConsensusMember;
  final bool isConsensusSummaryRow;

  const LogicalChainRow({
    required this.sourceName,
    required this.sentimentSummary,
    required this.explicitChains,
    required this.implicitChains,
    required this.maxChainLength,
    required this.isConsensusMember,
    this.isConsensusSummaryRow = false,
  });
}

class ConsensusLogicalChainAgent {
  static List<LogicalChainRow> buildTable(
    List<ConsensusVoteModelEntry> eligibleModels,
    ConsensusSummaryResult summaryResult,
  ) {
    final rows = <LogicalChainRow>[];
    int consensusMaxChain = 0;
    int consensusExplicitMax = 0;
    int consensusImplicitMax = 0;

    for (final m in eligibleModels) {
      final isMember = m.summary.trim() == summaryResult.consensusSummaryVerbatim;
      final depth = m.maxChainDepth;
      if (isMember && depth > consensusMaxChain) {
        consensusMaxChain = depth;
        consensusExplicitMax = m.explicitChains;
        consensusImplicitMax = m.implicitChains;
      }
      rows.add(
        LogicalChainRow(
          sourceName: m.label,
          sentimentSummary: m.summary.trim(),
          explicitChains: m.explicitChains,
          implicitChains: m.implicitChains,
          maxChainLength: depth,
          isConsensusMember: isMember,
        ),
      );
    }

    rows.insert(
      0,
      LogicalChainRow(
        sourceName: 'Consensus Summary (${summaryResult.ratioLabel})',
        sentimentSummary: summaryResult.consensusSummaryVerbatim,
        explicitChains: consensusExplicitMax,
        implicitChains: consensusImplicitMax,
        maxChainLength: consensusMaxChain,
        isConsensusMember: true,
        isConsensusSummaryRow: true,
      ),
    );
    return rows;
  }
}

class ConsensusGalaxyPanel extends StatefulWidget {
  final List<ConsensusVoteModelEntry> entries;
  final String? overrideSummary;
  final String? overrideRatio;

  const ConsensusGalaxyPanel({
    super.key,
    required this.entries,
    this.overrideSummary,
    this.overrideRatio,
  });

  @override
  State<ConsensusGalaxyPanel> createState() => _ConsensusGalaxyPanelState();
}

class _ConsensusGalaxyPanelState extends State<ConsensusGalaxyPanel> {
  Offset _orbitOffset = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final eligible = widget.entries.where((m) => !m.isExcluded).toList();
    final excluded = widget.entries.where((m) => m.isExcluded).toList();
    final summaryResult = ConsensusSummaryResult.evaluate(eligible);
    final chainRows = ConsensusLogicalChainAgent.buildTable(eligible, summaryResult);
    final ratioText = (widget.overrideRatio != null && widget.overrideRatio!.contains('/'))
        ? widget.overrideRatio!
        : summaryResult.ratioLabel;
    final summaryText = (widget.overrideSummary != null && widget.overrideSummary!.trim().isNotEmpty)
        ? widget.overrideSummary!.trim()
        : summaryResult.consensusSummaryVerbatim;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: VColors.fillCell,
              borderRadius: BorderRadius.circular(VRadius.md),
              border: Border.all(color: VColors.borderLight, width: 0.6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: VColors.accentBlue,
                        borderRadius: BorderRadius.circular(VRadius.full),
                      ),
                      child: Text(
                        ratioText,
                        style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Luminance: ${(summaryResult.consensusMemberCount / math.max(1, summaryResult.totalResponses) * 100).round()}% (${summaryResult.consensusMemberCount} members)',
                      style: VType.caption(color: VColors.textSecondary),
                    ),
                    if (excluded.isNotEmpty) ...[
                      const Spacer(),
                      Text(
                        'Isolated: ${excluded.map((e) => e.label).join(", ")}',
                        style: VType.caption(color: VColors.accentGold),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  summaryText,
                  style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600).copyWith(fontSize: 13.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            flex: 4,
            child: GestureDetector(
              onPanUpdate: (d) => setState(() => _orbitOffset += d.delta * 0.01),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xCC070707),
                  borderRadius: BorderRadius.circular(VRadius.lg),
                  border: Border.all(color: VColors.borderLight, width: 0.6),
                ),
                child: CustomPaint(
                  painter: _ConstellationPainter(
                    models: eligible,
                    summaryResult: summaryResult,
                    orbitOffset: _orbitOffset,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: VColors.fillRecessed,
                borderRadius: BorderRadius.circular(VRadius.md),
                border: Border.all(color: VColors.borderLight, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text('Source / Grouping', style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w700)),
                      ),
                      Expanded(
                        flex: 5,
                        child: Text('Simplified Takeaway', style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w700)),
                      ),
                      SizedBox(
                        width: 58,
                        child: Text('Explicit', textAlign: TextAlign.right, style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w700)),
                      ),
                      SizedBox(
                        width: 58,
                        child: Text('Implicit', textAlign: TextAlign.right, style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w700)),
                      ),
                      SizedBox(
                        width: 72,
                        child: Text('Max Chain', textAlign: TextAlign.right, style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.separated(
                      itemCount: chainRows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 3),
                      itemBuilder: (context, idx) {
                        final r = chainRows[idx];
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: r.isConsensusSummaryRow ? VColors.accentBlue.withValues(alpha: 0.22) : VColors.fillCell,
                            borderRadius: BorderRadius.circular(VRadius.sm),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Row(
                                  children: [
                                    Icon(
                                      r.isConsensusSummaryRow
                                          ? Icons.public_rounded
                                          : (r.isConsensusMember ? Icons.check_circle_rounded : Icons.change_circle_outlined),
                                      size: 13,
                                      color: r.isConsensusMember ? VColors.accentBlue : VColors.accentOrange,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        r.sourceName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VType.caption(
                                          color: VColors.textPrimary,
                                          weight: r.isConsensusSummaryRow ? FontWeight.w700 : FontWeight.w500,
                                        ).copyWith(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 5,
                                child: Text(
                                  r.sentimentSummary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VType.caption(color: VColors.textSecondary).copyWith(fontSize: 11.5),
                                ),
                              ),
                              SizedBox(
                                width: 58,
                                child: Text('${r.explicitChains}', textAlign: TextAlign.right, style: VType.caption(color: VColors.textPrimary)),
                              ),
                              SizedBox(
                                width: 58,
                                child: Text('${r.implicitChains}', textAlign: TextAlign.right, style: VType.caption(color: VColors.textPrimary)),
                              ),
                              SizedBox(
                                width: 72,
                                child: Text(
                                  '${r.maxChainLength}',
                                  textAlign: TextAlign.right,
                                  style: VType.caption(
                                    color: r.isConsensusSummaryRow ? VColors.accentTeal : VColors.textPrimary,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  final List<ConsensusVoteModelEntry> models;
  final ConsensusSummaryResult summaryResult;
  final Offset orbitOffset;

  _ConstellationPainter({
    required this.models,
    required this.summaryResult,
    required this.orbitOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rx = size.width * 0.34;
    final ry = size.height * 0.32;

    final memberRatio = summaryResult.totalResponses == 0
        ? 0.5
        : (summaryResult.consensusMemberCount / summaryResult.totalResponses).clamp(0.2, 1.0);
    final consensusLuminanceAlpha = (0.30 + 0.65 * memberRatio).clamp(0.30, 0.95);
    final consensusGlowSigma = 10.0 + (18.0 * memberRatio);

    canvas.drawCircle(
      center,
      20.0 + (memberRatio * 8.0),
      Paint()
        ..color = VColors.accentBlue.withValues(alpha: consensusLuminanceAlpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, consensusGlowSigma),
    );
    canvas.drawCircle(
      center,
      14.0,
      Paint()..color = Color.lerp(VColors.accentBlue, Colors.white, 0.35 + (0.55 * memberRatio))!,
    );

    final points = <Offset>[];
    final angles = <double>[];
    for (var i = 0; i < models.length; i++) {
      final m = models[i];
      final isAgreeing = m.summary.trim() == summaryResult.consensusSummaryVerbatim;
      final distanceFactor = isAgreeing ? 0.78 : 1.08;
      final angle = (-math.pi / 2) + (2 * math.pi * i / math.max(1, models.length)) + orbitOffset.dx;
      final pt = Offset(
        center.dx + math.cos(angle) * (rx * distanceFactor),
        center.dy + math.sin(angle) * (ry * distanceFactor),
      );
      points.add(pt);
      angles.add(angle);
      canvas.drawLine(
        center,
        pt,
        Paint()
          ..color = (isAgreeing ? VColors.accentBlue : VColors.accentOrange).withValues(alpha: isAgreeing ? 0.45 : 0.25)
          ..strokeWidth = isAgreeing ? 1.5 : 1.0,
      );
    }

    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        if (models[i].summary.trim() == models[j].summary.trim()) {
          canvas.drawLine(
            points[i],
            points[j],
            Paint()
              ..color = VColors.accentTeal.withValues(alpha: 0.35)
              ..strokeWidth = 1.2,
          );
        }
      }
    }

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final m = models[i];
      final planetRadius = (7.0 + (m.maxChainDepth * 2.0)).clamp(8.0, 20.0);
      canvas.drawCircle(
        pt,
        planetRadius * 1.45,
        Paint()
          ..color = m.color.withValues(alpha: 0.38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(pt, planetRadius, Paint()..color = m.color);

      final tp = TextPainter(
        text: TextSpan(
          text: '${m.label} (L=${m.maxChainDepth})',
          style: const TextStyle(color: VColors.textPrimary, fontSize: 10.5, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final placeAbove = math.sin(angles[i]) < 0;
      final lx = (pt.dx - tp.width / 2).clamp(8.0, math.max<double>(8.0, size.width - tp.width - 8.0)).toDouble();
      final rawLy = placeAbove ? (pt.dy - planetRadius - tp.height - 5) : (pt.dy + planetRadius + 5);
      final ly = rawLy.clamp(6.0, math.max<double>(6.0, size.height - tp.height - 6.0)).toDouble();
      final pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(lx - 5, ly - 1.5, tp.width + 10, tp.height + 3),
        const Radius.circular(6),
      );
      canvas.drawRRect(pill, Paint()..color = const Color(0xCC0A0D14));
      tp.paint(canvas, Offset(lx, ly));
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter oldDelegate) => true;
}
