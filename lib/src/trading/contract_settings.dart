import '../i18n/client_messages.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../api.dart' show clientErrorMessage;
import '../auth/auth_sheet.dart';
import '../models.dart';
import '../option_market.dart';
import '../ui/client_colors.dart';
import '../ui/client_components.dart';

class TradeSymbolHeader extends StatelessWidget {
  const TradeSymbolHeader({
    required this.instrument,
    required this.latestPrice,
    required this.onRefresh,
    required this.onChart,
    this.onSelectSymbol,
    super.key,
  });

  final Instrument instrument;
  final double? latestPrice;
  final VoidCallback onRefresh;
  final VoidCallback onChart;
  final VoidCallback? onSelectSymbol;

  @override
  Widget build(BuildContext context) {
    final change = instrument.change24h;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                key: const ValueKey('trade-symbol-selector'),
                onTap: onSelectSymbol,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          instrument.displayName.replaceAll('-', ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      if (instrument.isDerivative)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: LText(
                            instrument.contractLabel,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Icon(
                        Icons.arrow_drop_down,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                change == null
                    ? '--'
                    : '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                style: TextStyle(
                  color: change == null
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : change >= 0
                      ? Theme.of(context).colorScheme.tertiary
                      : Theme.of(context).colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: clientLabel(context, 'K线'),
          onPressed: onChart,
          style: IconButton.styleFrom(
            backgroundColor: Colors.transparent,
            side: BorderSide.none,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.candlestick_chart_outlined, size: 20),
        ),
        IconButton(
          tooltip: clientLabel(context, '更多'),
          onPressed: onRefresh,
          style: IconButton.styleFrom(
            backgroundColor: Colors.transparent,
            side: BorderSide.none,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.more_horiz, size: 21),
        ),
      ],
    );
  }
}

class ProductLifecyclePanel extends StatelessWidget {
  const ProductLifecyclePanel({
    required this.state,
    required this.instrument,
    required this.latestPrice,
    super.key,
  });

  final AppState state;
  final Instrument instrument;
  final double? latestPrice;

  @override
  Widget build(BuildContext context) {
    final isOption = instrument.isOption;
    final reference = state.optionReference;
    final underlyingPrice = reference?.underlyingIndexPrice;
    final strike = scaledAmount(
      instrument.strikePriceUnits == null
          ? null
          : BigInt.from(instrument.strikePriceUnits!),
      instrument.quoteScaleUnits,
    );
    final intrinsic = reference?.intrinsicValue;
    final chain = optionChain(instrument, state.instruments);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOption ? Icons.auto_graph : Icons.event_available_outlined,
                size: 18,
                color: ClientColors.warningFor(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: LText(
                  isOption ? '期权合约' : '交割合约生命周期',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                instrument.mode.productLine,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              LifecycleChip(
                label: clientLabel(context, '状态'),
                value: instrument.status,
              ),
              if (instrument.mode == ProductMode.inverseDelivery)
                LifecycleChip(
                  label: clientLabel(context, '每张面值'),
                  value:
                      (instrument.notionalMultiplierUnits ?? 0) > 0 &&
                          (instrument.quoteScaleUnits ?? 0) > 0
                      ? '${scaledAmount(BigInt.from(instrument.notionalMultiplierUnits!), instrument.quoteScaleUnits)} ${instrument.quoteAsset}'
                      : '--',
                ),
              LifecycleChip(
                label: clientLabel(context, '到期'),
                value: shortDateTime(instrument.expiryTime),
              ),
              LifecycleChip(
                label: isOption ? '行权' : '交割',
                value: shortDateTime(instrument.deliveryTime),
              ),
              LifecycleChip(
                label: instrument.isDelivery ? '距到期' : '剩余',
                value: timeLeft(instrument.expiryTime),
              ),
              LifecycleChip(
                label: clientLabel(context, '结算'),
                value: instrument.settlementMethod ?? '--',
              ),
              LifecycleChip(
                label: clientLabel(context, '账户'),
                value: instrument.mode.accountType,
              ),
              if (isOption)
                LifecycleChip(
                  label: clientLabel(context, '期权类型'),
                  value: switch (instrument.optionType) {
                    'CALL' => '看涨 CALL',
                    'PUT' => '看跌 PUT',
                    _ => '--',
                  },
                ),
              if (isOption)
                LifecycleChip(
                  label: clientLabel(context, '标的'),
                  value:
                      '${instrument.baseAsset} · ${instrument.underlyingInstrumentId ?? '--'}',
                ),
            ],
          ),
          if (isOption) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                MetricPill(
                  label: clientLabel(context, '标的指数'),
                  value: underlyingPrice == null
                      ? '--'
                      : money(
                          underlyingPrice,
                          digits: instrument.pricePrecision,
                        ),
                  color: Theme.of(context).colorScheme.secondary,
                ),
                MetricPill(
                  label: clientLabel(context, '行权价'),
                  value: '$strike ${instrument.quoteAsset}',
                  color: ClientColors.warningFor(context),
                ),
                MetricPill(
                  label: clientLabel(context, '权利金'),
                  value: reference == null
                      ? '--'
                      : money(
                          reference.premiumPrice,
                          digits: instrument.pricePrecision,
                        ),
                  color: Theme.of(context).colorScheme.tertiary,
                ),
                MetricPill(
                  label: clientLabel(context, '内在价值'),
                  value: intrinsic == null
                      ? '--'
                      : money(intrinsic, digits: instrument.pricePrecision),
                  color: intrinsic != null && intrinsic > 0
                      ? Theme.of(context).colorScheme.tertiary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                MetricPill(
                  label: clientLabel(context, '同到期远期价'),
                  value: reference == null
                      ? '--'
                      : money(
                          reference.sameExpiryForwardPrice,
                          digits: instrument.pricePrecision,
                        ),
                  color: ClientColors.warningFor(context),
                ),
                for (final entry in <String, double?>{
                  '隐含波动率%': reference?.greeks == null
                      ? null
                      : reference!.greeks!.impliedVolatility * 100,
                  '远期 Delta': reference?.greeks?.forwardDelta,
                  '远期 Gamma': reference?.greeks?.forwardGamma,
                  'Vega / 波动率1%': reference?.greeks?.vegaPerVolPoint,
                  'Theta / 天': reference?.greeks?.thetaPerDay,
                }.entries)
                  MetricPill(
                    label: entry.key,
                    value: entry.value == null
                        ? '--'
                        : '${money(entry.value!, digits: entry.key == '远期 Gamma' ? 10 : 6)}${entry.key.startsWith('Vega') || entry.key.startsWith('Theta') ? ' ${instrument.quoteAsset}' : ''}',
                    color: Theme.of(context).colorScheme.secondary,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            LText(
              'Black-76 参考值 · 零贴现 · 每1 ${instrument.baseAsset}',
              style: const TextStyle(fontSize: 11),
            ),
            LText(
              reference == null
                  ? '参考报价暂不可用或已过期'
                  : reference.greeks == null
                  ? '当前报价无法在参考模型下求得隐含波动率'
                  : '报价时间 ${shortDateTime(reference.asOf)}',
              style: const TextStyle(fontSize: 11),
            ),
            const SizedBox(height: 8),
            if (chain.isEmpty)
              const LText('暂无同到期期权链')
            else
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '↗ 看涨 CALL',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 84,
                            child: Text(
                              clientLabel(context, '行权价'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '看跌 PUT ↘',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final row in chain)
                      Container(
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final contract in row.calls)
                                    _OptionChainCell(
                                      key: ValueKey(
                                        'option-chain-${contract.instrumentId}',
                                      ),
                                      contract: contract,
                                      selected:
                                          contract.instrumentId ==
                                          instrument.instrumentId,
                                      isCall: true,
                                      onTap: () => unawaited(
                                        state.selectSymbol(contract.symbol),
                                      ),
                                    ),
                                  if (row.calls.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 10),
                                      child: Text(
                                        '—',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              width: 84,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                border: Border.symmetric(
                                  vertical: BorderSide(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                              child: Text(
                                scaledAmount(
                                  row.strikeUnits,
                                  instrument.quoteScaleUnits,
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final contract in row.puts)
                                    _OptionChainCell(
                                      key: ValueKey(
                                        'option-chain-${contract.instrumentId}',
                                      ),
                                      contract: contract,
                                      selected:
                                          contract.instrumentId ==
                                          instrument.instrumentId,
                                      isCall: false,
                                      onTap: () => unawaited(
                                        state.selectSymbol(contract.symbol),
                                      ),
                                    ),
                                  if (row.puts.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 10),
                                      child: Text(
                                        '—',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ] else ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: MetricPill(
                    label: clientLabel(context, '方向'),
                    value: instrument.mode == ProductMode.inverseDelivery
                        ? '币本位反向'
                        : 'U本位正向',
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricPill(
                    label: clientLabel(context, '结算资产'),
                    value: instrument.settleAsset,
                    color: ClientColors.warningFor(context),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricPill(
                    label: clientLabel(context, '最大杠杆'),
                    value: '${(instrument.maxLeveragePpm / 1000000).round()}x',
                    color: Theme.of(context).colorScheme.tertiary,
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

class LifecycleChip extends StatelessWidget {
  const LifecycleChip({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 96, maxWidth: 168),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LText(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class ContractQuickSettings extends StatelessWidget {
  const ContractQuickSettings({
    required this.marginMode,
    required this.leverage,
    this.showLeverage = true,
    required this.positionMode,
    required this.onMarginMode,
    required this.onPositionMode,
    super.key,
  });

  final String marginMode;
  final String leverage;
  final bool showLeverage;
  final String positionMode;
  final ValueChanged<String> onMarginMode;
  final ValueChanged<String> onPositionMode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TradeSettingButton(
            label: marginMode == 'ISOLATED' ? '逐仓' : '全仓',
            onTap: () =>
                onMarginMode(marginMode == 'ISOLATED' ? 'CROSS' : 'ISOLATED'),
          ),
        ),
        const SizedBox(width: 5),
        if (showLeverage)
          Expanded(
            child: TradeSettingButton(
              label: clientLabel(context, '杠杆'),
              onTap: () {
                final state = AppScope.of(context);
                if (!state.isLoggedIn) {
                  showAuthSheet(context);
                  return;
                }
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => TradingLeverageSheet(
                    state: state,
                    instrument: state.selectedInstrument,
                    marginMode: marginMode,
                  ),
                );
              },
            ),
          ),
        const SizedBox(width: 5),
        Expanded(
          child: TradeSettingButton(
            label: positionMode == 'HEDGE' ? '双' : '单',
            onTap: () =>
                onPositionMode(positionMode == 'HEDGE' ? 'ONE_WAY' : 'HEDGE'),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          flex: 4,
          child: LText(
            _fundingLabel(AppScope.of(context)),
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 9.5,
              height: 1.12,
            ),
          ),
        ),
      ],
    );
  }
}

class TradeSettingButton extends StatelessWidget {
  const TradeSettingButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: LText(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

String _fundingLabel(AppState state) {
  if (!state.mode.isPerpetual) return '';
  final metrics =
      state.marketMetrics['${state.mode.productLine}:${state.selectedSymbol}'];
  final rate = parseInt64(metrics?['fundingRatePpm']);
  return '资金费率\n${rate == null ? '--' : '${(rate / 10000).toStringAsFixed(4)}%'}';
}

class TradingLeverageSheet extends StatefulWidget {
  const TradingLeverageSheet({
    required this.state,
    required this.instrument,
    required this.marginMode,
    super.key,
  });
  final AppState state;
  final Instrument instrument;
  final String marginMode;
  @override
  State<TradingLeverageSheet> createState() => _TradingLeverageSheetState();
}

class _TradingLeverageSheetState extends State<TradingLeverageSheet> {
  final controller = TextEditingController();
  late final int? userId;
  late final String? token;
  Map<String, dynamic>? setting;
  bool loading = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    userId = widget.state.userId;
    token = widget.state.session?.accessToken;
    unawaited(load());
  }

  bool get sameSession =>
      userId != null &&
      widget.state.userId == userId &&
      widget.state.session?.accessToken == token;
  Future<void> load() async {
    try {
      if (!sameSession) throw StateError('请先登录');
      final row = await widget.state.api.leverageSetting(
        userId!,
        widget.instrument,
        widget.marginMode,
      );
      if (!mounted) return;
      if (!sameSession) throw StateError('登录状态已变化，请重新打开');
      final maximum = parseInt64(row['maxLeveragePpm']);
      final current = parseInt64(row['leveragePpm']);
      if (maximum == null ||
          current == null ||
          maximum < 1000000 ||
          current < 1000000 ||
          current > maximum) {
        throw StateError('杠杆配置尚未就绪');
      }
      setState(() {
        setting = row;
        controller.text = scaledAmount(BigInt.from(current), 1000000);
        loading = false;
      });
    } catch (cause) {
      if (mounted) {
        setState(() {
          error = '加载杠杆失败：${clientErrorMessage(cause)}';
          loading = false;
        });
      }
    }
  }

  Future<void> save() async {
    if (saving || setting == null) return;
    final ppm = decimalIncrement(controller.text, 1, scaleUnits: 1000000);
    if (!sameSession ||
        ppm == null ||
        ppm < 1000000 ||
        ppm > asInt(setting!['maxLeveragePpm'])) {
      setState(() => error = sameSession ? '请输入有效范围内的杠杆倍数' : '登录状态已变化，请重新打开');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.state.api.updateLeverage(
        userId!,
        widget.instrument,
        widget.marginMode,
        ppm,
      );
      if (!mounted) return;
      if (!sameSession) {
        setState(() => error = '登录状态已变化，请核对设置');
        return;
      }
      widget.state.leverageUpdated();
      Navigator.pop(context);
    } catch (cause) {
      if (mounted) {
        setState(() => error = '修改杠杆失败：${clientErrorMessage(cause)}');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      16,
      16,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LText(
            '${widget.instrument.symbol} · ${widget.marginMode == 'ISOLATED' ? '逐仓' : '全仓'}杠杆',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (loading) const LinearProgressIndicator(),
          if (setting != null) ...[
            LText('允许范围 1–${asInt(setting!['maxLeveragePpm']) / 1000000}×'),
            TextField(
              controller: controller,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: clientLabel(context, '杠杆倍数'),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: saving ? null : save,
              child: LText(saving ? '保存中…' : '保存杠杆'),
            ),
          ],
          if (error != null)
            LText(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
  );
}

Future<void> showSymbolPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _SymbolPickerSheet(),
  );
}

class _SymbolPickerSheet extends StatefulWidget {
  const _SymbolPickerSheet();

  @override
  State<_SymbolPickerSheet> createState() => _SymbolPickerSheetState();
}

class _SymbolPickerSheetState extends State<_SymbolPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final query = _query.trim().toLowerCase();
    final items = state.visibleInstruments.where((item) {
      if (query.isEmpty) return true;
      return item.symbol.toLowerCase().contains(query) ||
          item.displayName.toLowerCase().contains(query) ||
          item.baseAsset.toLowerCase().contains(query);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: LText(
                      '选择${state.mode.label}交易对',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: false,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: clientLabel(context, '搜索币种 / 交易对'),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: items.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: LText('暂无匹配的交易对')),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final selected = item.symbol == state.selectedSymbol;
                          final price =
                              state.latestPriceFor(item) ?? item.lastPrice;
                          final change = item.change24h;
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            selected: selected,
                            selectedTileColor: colors.primary.withValues(
                              alpha: 0.08,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.displayName,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                if (item.isDerivative) ...[
                                  const SizedBox(width: 6),
                                  LText(
                                    item.contractLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      price == null
                                          ? '--'
                                          : money(
                                              price,
                                              digits: item.pricePrecision,
                                            ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (change != null)
                                      Text(
                                        '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: change >= 0
                                              ? colors.tertiary
                                              : colors.error,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 8),
                                if (selected)
                                  Icon(
                                    Icons.check,
                                    size: 18,
                                    color: colors.primary,
                                  )
                                else
                                  const SizedBox(width: 18),
                              ],
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              unawaited(state.selectSymbol(item.symbol));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionChainCell extends StatelessWidget {
  const _OptionChainCell({
    super.key,
    required this.contract,
    required this.selected,
    required this.isCall,
    required this.onTap,
  });

  final Instrument contract;
  final bool selected;
  final bool isCall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = isCall ? colors.tertiary : colors.error;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: selected
            ? BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                border: Border.all(color: colors.primary, width: 1.2),
              )
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              contract.symbol,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? colors.primary : accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              contract.status == 'TRADING' ? '交易中' : contract.status,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9.5,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
