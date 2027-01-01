import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../account_records.dart' show formatExecutionPrice;
import '../api.dart';
import '../app_state.dart';
import '../i18n/client_messages.dart';
import '../models.dart';
import '../ui/client_components.dart';
import '../ui/floating_toast.dart';
import '../ui/theme/tokens.dart';

const int _maxTiersPerSide = 5;

Future<void> showPositionTpSlSheet(
  BuildContext context,
  AppState state,
  Position position,
  Instrument instrument,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PositionTpSlSheet(
      state: state,
      position: position,
      instrument: instrument,
    ),
  );
}

class _TierDraft {
  _TierDraft({this.existingId, String price = '', String qty = ''})
      : priceController = TextEditingController(text: price),
        qtyController = TextEditingController(text: qty);

  final int? existingId;
  final TextEditingController priceController;
  final TextEditingController qtyController;

  void dispose() {
    priceController.dispose();
    qtyController.dispose();
  }
}

class _PositionTpSlSheet extends StatefulWidget {
  const _PositionTpSlSheet({
    required this.state,
    required this.position,
    required this.instrument,
  });

  final AppState state;
  final Position position;
  final Instrument instrument;

  @override
  State<_PositionTpSlSheet> createState() => _PositionTpSlSheetState();
}

class _PositionTpSlSheetState extends State<_PositionTpSlSheet> {
  final List<_TierDraft> _tpTiers = [];
  final List<_TierDraft> _slTiers = [];
  late final List<TriggerOrderModel> _existingTriggers;
  String _priceSource = 'MARK';
  bool _submitting = false;

  int get _positionQtySteps => widget.position.signedQuantitySteps.abs();

  @override
  void initState() {
    super.initState();
    _existingTriggers = widget.state.openTriggerOrders
        .where(
          (t) =>
              t.status == 'PENDING' &&
              (t.instrumentId == widget.instrument.instrumentId ||
                  t.symbol == widget.position.symbol) &&
              t.positionSide == widget.position.positionSide &&
              (t.triggerType == 'TAKE_PROFIT' || t.triggerType == 'STOP_LOSS'),
        )
        .toList();
    if (_existingTriggers.isNotEmpty) {
      _priceSource = _existingTriggers.first.priceSource;
    }
    for (final t in _existingTriggers) {
      final priceStr = formatExecutionPrice(
        t.triggerPriceTicks,
        widget.instrument.priceTickUnits,
        widget.instrument.quoteScaleUnits?.toString(),
      );
      final draft = _TierDraft(
        existingId: t.triggerOrderId,
        price: priceStr == '--' ? '' : priceStr,
        qty: '${t.quantitySteps}',
      );
      if (t.triggerType == 'TAKE_PROFIT') {
        _tpTiers.add(draft);
      } else {
        _slTiers.add(draft);
      }
    }
    if (_tpTiers.isEmpty && _slTiers.isEmpty) {
      _tpTiers.add(_TierDraft(qty: '$_positionQtySteps'));
      _slTiers.add(_TierDraft(qty: '$_positionQtySteps'));
    }
  }

  @override
  void dispose() {
    for (final t in _tpTiers) {
      t.dispose();
    }
    for (final t in _slTiers) {
      t.dispose();
    }
    super.dispose();
  }

  int _priceToTicks(String raw) {
    final value = double.tryParse(raw.trim());
    if (value == null || !value.isFinite || value <= 0) return 0;
    return widget.instrument.ticksFromPrice(value);
  }

  void _addTier(bool isTp) {
    final list = isTp ? _tpTiers : _slTiers;
    if (list.length >= _maxTiersPerSide) {
      showClientToast(
        context,
        '${isTp ? '止盈' : '止损'}最多支持 $_maxTiersPerSide 个档位',
        tone: ClientToastTone.warning,
      );
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => list.add(_TierDraft()));
  }

  void _removeTier(bool isTp, int index) {
    final list = isTp ? _tpTiers : _slTiers;
    if (index < 0 || index >= list.length) return;
    HapticFeedback.lightImpact();
    setState(() {
      list.removeAt(index).dispose();
    });
  }

  Future<void> _clearAll() async {
    if (_existingTriggers.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _submitting = true);
    try {
      final userId = widget.state.userId;
      if (userId != null) {
        for (final t in _existingTriggers) {
          await widget.state.api.cancelTriggerOrder(
            userId,
            t.triggerOrderId,
            productLine: widget.state.mode.productLine,
          );
        }
        unawaited(widget.state.refreshPrivateData());
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      showClientToast(context, '已清除全部仓位止盈止损', tone: ClientToastTone.success);
    } catch (error) {
      if (!mounted) return;
      showClientToast(
        context,
        clientErrorMessage(error),
        tone: ClientToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submit() async {
    final userId = widget.state.userId;
    if (userId == null) return;

    List<({String type, int ticks, int qty})>? collect(
      List<_TierDraft> drafts,
      String type,
    ) {
      final out = <({String type, int ticks, int qty})>[];
      var totalQty = 0;
      for (final d in drafts) {
        final priceRaw = d.priceController.text.trim();
        final qtyRaw = d.qtyController.text.trim();
        if (priceRaw.isEmpty && qtyRaw.isEmpty) continue;
        final ticks = _priceToTicks(priceRaw);
        final qty = int.tryParse(qtyRaw) ?? 0;
        if (ticks <= 0 || qty <= 0) {
          showClientToast(
            context,
            '请为每个${type == 'TAKE_PROFIT' ? '止盈' : '止损'}档位填写有效价格与数量',
            tone: ClientToastTone.warning,
          );
          return null;
        }
        totalQty += qty;
        out.add((type: type, ticks: ticks, qty: qty));
      }
      if (totalQty > _positionQtySteps) {
        showClientToast(
          context,
          '${type == 'TAKE_PROFIT' ? '止盈' : '止损'}总数量不能超过当前持仓数量（$_positionQtySteps）',
          tone: ClientToastTone.warning,
        );
        return null;
      }
      return out;
    }

    final tpItems = collect(_tpTiers, 'TAKE_PROFIT');
    if (tpItems == null) return;
    final slItems = collect(_slTiers, 'STOP_LOSS');
    if (slItems == null) return;
    final all = [...tpItems, ...slItems];
    if (all.isEmpty && _existingTriggers.isEmpty) {
      showClientToast(context, '请至少设置一个止盈或止损档位', tone: ClientToastTone.warning);
      return;
    }

    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();
    try {
      for (final existing in _existingTriggers) {
        await widget.state.api.cancelTriggerOrder(
          userId,
          existing.triggerOrderId,
          productLine: widget.state.mode.productLine,
        );
      }
      final closeSide = widget.position.isLong ? 'SELL' : 'BUY';
      for (final item in all) {
        await widget.state.api.placeTriggerOrder(
          userId: userId,
          instrumentId: widget.instrument.instrumentId,
          side: closeSide,
          positionSide: widget.position.positionSide,
          marginMode: widget.position.marginMode,
          triggerType: item.type,
          triggerPriceTicks: item.ticks,
          priceSource: _priceSource,
          orderType: 'MARKET',
          priceTicks: 0,
          quantitySteps: item.qty,
          productLine: widget.state.mode.productLine,
        );
      }
      unawaited(widget.state.refreshPrivateData());
      if (!mounted) return;
      Navigator.of(context).pop();
      showClientToast(context, '仓位多档止盈止损已更新', tone: ClientToastTone.success);
    } catch (error) {
      if (!mounted) return;
      showClientToast(
        context,
        clientErrorMessage(error),
        tone: ClientToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildTierSection(String title, bool isTp, List<_TierDraft> list) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final accent = isTp ? tokens.upBase : tokens.downBase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(SurprisingTokens.radius2xs),
              ),
            ),
            const SizedBox(width: SurprisingTokens.space2),
            Expanded(
              child: LText(
                '$title (${list.length}/$_maxTiersPerSide)',
                style: TextStyle(
                  fontSize: SurprisingTokens.textSm,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: list.length >= _maxTiersPerSide
                  ? null
                  : () => _addTier(isTp),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const LText('添加档位'),
            ),
          ],
        ),
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: SurprisingTokens.space2),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: list[i].priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(
                      fontSize: SurprisingTokens.textSm,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: '${isTp ? '止盈' : '止损'}价 #${i + 1}',
                    ),
                  ),
                ),
                const SizedBox(width: SurprisingTokens.space2),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: list[i].qtyController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: SurprisingTokens.textSm,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: '张数 (≤$_positionQtySteps)',
                    ),
                  ),
                ),
                const SizedBox(width: SurprisingTokens.space1),
                IconButton(
                  onPressed: () => _removeTier(isTp, i),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        SurprisingTokens.space4,
        SurprisingTokens.space3,
        SurprisingTokens.space4,
        SurprisingTokens.space4 + viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: SurprisingTokens.space3),
                decoration: BoxDecoration(
                  color: colors.outline,
                  borderRadius: BorderRadius.circular(
                    SurprisingTokens.radiusPill,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LText(
                        '仓位多档止盈止损',
                        style: TextStyle(
                          fontSize: SurprisingTokens.textLg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: SurprisingTokens.spaceHalf),
                      Text(
                        '${widget.position.symbol} · ${widget.position.isLong ? '多' : '空'} · 持仓 $_positionQtySteps 张',
                        style: TextStyle(
                          fontSize: SurprisingTokens.textXs,
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: SurprisingTokens.space3),
            Row(
              children: [
                LText(
                  '触发价格类型',
                  style: TextStyle(
                    fontSize: SurprisingTokens.textXs,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: SurprisingTokens.space3),
                Expanded(
                  child: SmallDropdown(
                    value: _priceSource,
                    values: const ['MARK', 'LAST', 'INDEX'],
                    labelBuilder: (v) => switch (v) {
                      'MARK' => '标记价格',
                      'LAST' => '最新价格',
                      _ => '指数价格',
                    },
                    onChanged: (next) => setState(() => _priceSource = next),
                  ),
                ),
              ],
            ),
            const SizedBox(height: SurprisingTokens.space3),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTierSection('止盈档位', true, _tpTiers),
                    const SizedBox(height: SurprisingTokens.space2),
                    _buildTierSection('止损档位', false, _slTiers),
                  ],
                ),
              ),
            ),
            const SizedBox(height: SurprisingTokens.space3),
            Row(
              children: [
                if (_existingTriggers.isNotEmpty) ...[
                  Expanded(
                    child: SizedBox(
                      height: SurprisingTokens.controlLg,
                      child: OutlinedButton(
                        onPressed: _submitting ? null : _clearAll,
                        child: const LText('全部清除'),
                      ),
                    ),
                  ),
                  const SizedBox(width: SurprisingTokens.space2),
                ],
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: SurprisingTokens.controlLg,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: LText(_submitting ? '保存中...' : '保存止盈止损'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
