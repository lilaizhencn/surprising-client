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

Future<void> showOrderBracketSheet(
  BuildContext context,
  AppState state,
  OrderModel order,
  Instrument instrument,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _OrderBracketSheet(
      state: state,
      order: order,
      instrument: instrument,
    ),
  );
}

class _OrderBracketSheet extends StatefulWidget {
  const _OrderBracketSheet({
    required this.state,
    required this.order,
    required this.instrument,
  });

  final AppState state;
  final OrderModel order;
  final Instrument instrument;

  @override
  State<_OrderBracketSheet> createState() => _OrderBracketSheetState();
}

class _OrderBracketSheetState extends State<_OrderBracketSheet> {
  final _tpController = TextEditingController();
  final _slController = TextEditingController();
  String _priceSource = 'MARK';
  bool _hasExisting = false;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadExisting());
  }

  Future<void> _loadExisting() async {
    try {
      final list = await widget.state.api.orderBrackets(
        productLine: widget.state.mode.productLine,
      );
      if (!mounted) return;
      final match = list
          .where((row) => '${row['orderId']}' == '${widget.order.orderId}')
          .firstOrNull;
      if (match != null) {
        final tpTicks = parseInt64(match['takeProfitPriceTicks']) ?? 0;
        final slTicks = parseInt64(match['stopLossPriceTicks']) ?? 0;
        if (tpTicks > 0) {
          final formatted = formatExecutionPrice(
            tpTicks,
            widget.instrument.priceTickUnits,
            widget.instrument.quoteScaleUnits?.toString(),
          );
          if (formatted != '--') _tpController.text = formatted;
        }
        if (slTicks > 0) {
          final formatted = formatExecutionPrice(
            slTicks,
            widget.instrument.priceTickUnits,
            widget.instrument.quoteScaleUnits?.toString(),
          );
          if (formatted != '--') _slController.text = formatted;
        }
        final src = asString(match['tpSlPriceSource']);
        if (src == 'MARK' || src == 'LAST' || src == 'INDEX') {
          _priceSource = src;
        }
        _hasExisting = tpTicks > 0 || slTicks > 0;
      }
    } catch (_) {
      // Allow user to set fresh bracket even if list lookup fails.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _toTicks(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final val = double.tryParse(trimmed);
    if (val == null || !val.isFinite || val <= 0) return -1;
    return widget.instrument.ticksFromPrice(val);
  }

  Future<void> _save() async {
    final tp = _toTicks(_tpController.text);
    final sl = _toTicks(_slController.text);
    if (tp < 0 || sl < 0) {
      showClientToast(context, '请输入有效的止盈或止损价格', tone: ClientToastTone.warning);
      return;
    }
    if (tp == 0 && sl == 0) {
      if (_hasExisting) {
        await _clear();
      } else {
        showClientToast(context, '请至少设置一个止盈或止损价格', tone: ClientToastTone.warning);
      }
      return;
    }
    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();
    try {
      await widget.state.api.updateOrderBracket(
        orderId: widget.order.orderId,
        takeProfitPriceTicks: tp,
        stopLossPriceTicks: sl,
        tpSlPriceSource: _priceSource,
        productLine: widget.state.mode.productLine,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showClientToast(context, '委托止盈止损已保存', tone: ClientToastTone.success);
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

  Future<void> _clear() async {
    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();
    try {
      await widget.state.api.deleteOrderBracket(
        orderId: widget.order.orderId,
        productLine: widget.state.mode.productLine,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showClientToast(context, '委托止盈止损已撤销', tone: ClientToastTone.success);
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

  @override
  void dispose() {
    _tpController.dispose();
    _slController.dispose();
    super.dispose();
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
                borderRadius: BorderRadius.circular(SurprisingTokens.radiusPill),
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
                      '委托止盈止损',
                      style: TextStyle(
                        fontSize: SurprisingTokens.textLg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: SurprisingTokens.spaceHalf),
                    Text(
                      '${widget.order.symbol} · 订单 #${widget.order.orderId}',
                      style: TextStyle(
                        fontSize: SurprisingTokens.textXs,
                        color: colors.onSurfaceVariant,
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
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: SurprisingTokens.space6),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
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
            TextField(
              controller: _tpController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                fontSize: SurprisingTokens.textMd,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              decoration: const InputDecoration(
                labelText: '止盈触发价（选填）',
                hintText: '留空表示不设止盈',
              ),
            ),
            const SizedBox(height: SurprisingTokens.space3),
            TextField(
              controller: _slController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                fontSize: SurprisingTokens.textMd,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              decoration: const InputDecoration(
                labelText: '止损触发价（选填）',
                hintText: '留空表示不设止损',
              ),
            ),
            const SizedBox(height: SurprisingTokens.space4),
            Row(
              children: [
                if (_hasExisting) ...[
                  Expanded(
                    child: SizedBox(
                      height: SurprisingTokens.controlLg,
                      child: OutlinedButton(
                        onPressed: _submitting ? null : _clear,
                        child: const LText('撤销止盈止损'),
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
                      onPressed: _submitting ? null : _save,
                      child: LText(_submitting ? '保存中...' : '确认设置'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
