import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../api.dart';
import '../app_state.dart';
import '../i18n/client_messages.dart';
import '../models.dart';
import '../transfer_page.dart';
import '../ui/floating_toast.dart';
import '../ui/theme/tokens.dart';

Future<void> showPositionMarginSheet(
  BuildContext context,
  AppState state,
  Position position,
  Instrument instrument,
) async {
  if (position.marginMode != 'ISOLATED') {
    showClientToast(
      context,
      '仅逐仓模式支持手动调整保证金',
      tone: ClientToastTone.info,
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PositionMarginSheet(
      state: state,
      position: position,
      instrument: instrument,
    ),
  );
}

class _PositionMarginSheet extends StatefulWidget {
  const _PositionMarginSheet({
    required this.state,
    required this.position,
    required this.instrument,
  });

  final AppState state;
  final Position position;
  final Instrument instrument;

  @override
  State<_PositionMarginSheet> createState() => _PositionMarginSheetState();
}

class _PositionMarginSheetState extends State<_PositionMarginSheet> {
  final _amountController = TextEditingController();
  bool _addMode = true;
  bool _submitting = false;

  String get _settleAsset => widget.position.marginAsset.isEmpty
      ? widget.instrument.settleAsset
      : widget.position.marginAsset;

  int get _scaleUnits => widget.state.assetScaleUnits(_settleAsset) ?? 100000000;

  int get _availableUnits {
    final upper = _settleAsset.toUpperCase();
    for (final b in widget.state.balances) {
      if (b.asset.toUpperCase() == upper) {
        return math.max(0, b.availableUnits);
      }
    }
    return 0;
  }

  int get _currentMarginUnits =>
      math.max(0, widget.position.positionMarginUnits ?? 0);

  int get _maxUnits =>
      _addMode ? _availableUnits : math.max(0, _currentMarginUnits - 1);

  void _applyPercent(double ratio) {
    HapticFeedback.lightImpact();
    final units = (_maxUnits * ratio).floor();
    if (units <= 0) {
      _amountController.clear();
      return;
    }
    _amountController.text = scaledAmount(BigInt.from(units), _scaleUnits);
  }

  Future<void> _submit() async {
    final userId = widget.state.userId;
    if (userId == null) return;
    final raw = _amountController.text.trim();
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      showClientToast(context, '请输入有效的保证金数量', tone: ClientToastTone.warning);
      return;
    }
    final magnitude = (parsed * _scaleUnits).round();
    if (magnitude <= 0) {
      showClientToast(context, '输入数量过小', tone: ClientToastTone.warning);
      return;
    }
    if (!_addMode && magnitude >= _currentMarginUnits) {
      showClientToast(context, '减少金额必须小于当前持仓保证金', tone: ClientToastTone.warning);
      return;
    }
    if (_addMode && _availableUnits > 0 && magnitude > _availableUnits) {
      showClientToast(context, '超出当前可用余额', tone: ClientToastTone.warning);
      return;
    }
    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();
    try {
      final signed = _addMode ? '$magnitude' : '-$magnitude';
      final refId = 'app-margin-${DateTime.now().microsecondsSinceEpoch}';
      await widget.state.api.adjustPositionMargin(
        userId: userId,
        instrumentId: widget.instrument.instrumentId,
        productLine: widget.state.mode.productLine,
        marginMode: widget.position.marginMode,
        positionSide: widget.position.positionSide,
        amountUnits: signed,
        referenceId: refId,
        reason: _addMode ? 'app add position margin' : 'app reduce position margin',
      );
      unawaited(widget.state.refreshPrivateData());
      if (!mounted) return;
      Navigator.of(context).pop();
      showClientToast(
        context,
        _addMode ? '已提交增加保证金' : '已提交减少保证金',
        tone: ClientToastTone.success,
      );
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
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.tokens;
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
                      '调整保证金',
                      style: TextStyle(
                        fontSize: SurprisingTokens.textLg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: SurprisingTokens.spaceHalf),
                    Text(
                      '${widget.position.symbol} · 逐仓 · ${widget.position.isLong ? '多' : '空'}',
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
          Container(
            padding: const EdgeInsets.all(SurprisingTokens.space3),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(SurprisingTokens.radiusSm),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LText(
                        '当前持仓保证金',
                        style: TextStyle(
                          fontSize: SurprisingTokens.text2xs,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: SurprisingTokens.space1),
                      Text(
                        '${scaledAmount(BigInt.from(_currentMarginUnits), _scaleUnits)} $_settleAsset',
                        style: const TextStyle(
                          fontSize: SurprisingTokens.textSm,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          LText(
                            '可用余额',
                            style: TextStyle(
                              fontSize: SurprisingTokens.text2xs,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: SurprisingTokens.space1),
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const TransferPage(),
                                ),
                              );
                            },
                            child: Text(
                              '划转',
                              style: TextStyle(
                                fontSize: SurprisingTokens.text2xs,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: SurprisingTokens.space1),
                      Text(
                        '${scaledAmount(BigInt.from(_availableUnits), _scaleUnits)} $_settleAsset',
                        style: const TextStyle(
                          fontSize: SurprisingTokens.textSm,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: SurprisingTokens.space3),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: SurprisingTokens.controlMd,
                  child: _addMode
                      ? FilledButton(
                          onPressed: () => setState(() => _addMode = true),
                          child: const LText('增加保证金'),
                        )
                      : OutlinedButton(
                          onPressed: () => setState(() => _addMode = true),
                          child: const LText('增加保证金'),
                        ),
                ),
              ),
              const SizedBox(width: SurprisingTokens.space2),
              Expanded(
                child: SizedBox(
                  height: SurprisingTokens.controlMd,
                  child: !_addMode
                      ? FilledButton(
                          onPressed: () => setState(() => _addMode = false),
                          child: const LText('减少保证金'),
                        )
                      : OutlinedButton(
                          onPressed: () => setState(() => _addMode = false),
                          child: const LText('减少保证金'),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SurprisingTokens.space3),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontSize: SurprisingTokens.textMd,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: _addMode ? '增加数量' : '减少数量',
              suffixText: _settleAsset,
            ),
          ),
          const SizedBox(height: SurprisingTokens.space2),
          Row(
            children: [
              for (final entry in const [
                ('25%', 0.25),
                ('50%', 0.50),
                ('75%', 0.75),
                ('MAX', 1.0),
              ]) ...[
                Expanded(
                  child: SizedBox(
                    height: SurprisingTokens.controlSm,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        textStyle: const TextStyle(
                          fontSize: SurprisingTokens.textXs,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _applyPercent(entry.$2),
                      child: Text(entry.$1),
                    ),
                  ),
                ),
                if (entry.$1 != 'MAX')
                  const SizedBox(width: SurprisingTokens.space2),
              ],
            ],
          ),
          if (!_addMode) ...[
            const SizedBox(height: SurprisingTokens.space2),
            LText(
              '减少保证金会提高强平风险，且剩余保证金需高于维持保证金。',
              style: TextStyle(
                fontSize: SurprisingTokens.textXs,
                color: tokens.warning,
              ),
            ),
          ],
          const SizedBox(height: SurprisingTokens.space4),
          SizedBox(
            height: SurprisingTokens.controlLg,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              child: LText(_submitting ? '提交中...' : '确认调整'),
            ),
          ),
        ],
      ),
    );
  }
}
