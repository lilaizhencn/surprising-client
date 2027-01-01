import 'package:material_ui/material_ui.dart';
import '../account_records.dart' show exactAmountUnits;
import '../api.dart' show clientErrorMessage;
import '../app_state.dart';
import '../i18n/client_messages.dart';
import '../models.dart';
import '../ui/client_components.dart';
import '../ui/floating_toast.dart';
import '../ui/theme/tokens.dart';

const int _maxSubAccounts = 10;

String formatSubAccountPermissions(String raw) {
  final parts = raw
      .split(',')
      .map((s) => s.trim().toUpperCase())
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '交易与划转';
  return parts
      .map(
        (code) => switch (code) {
          'TRADE_SPOT' => '现货交易',
          'TRADE_CONTRACT' || 'TRADE_DERIVATIVES' => '合约交易',
          'TRADE_OPTION' => '期权交易',
          'TRANSFER' => '资金划转',
          'TRADING' => '交易与划转',
          'READONLY' || 'READ_ONLY' => '只读',
          'ALL' => '完全权限',
          _ => code,
        },
      )
      .join(' · ');
}

String formatSubAccountStatus(String raw) => switch (raw.trim().toUpperCase()) {
  'ACTIVE' => '正常',
  'FROZEN' => '已冻结',
  'DISABLED' => '已禁用',
  _ => raw,
};

class SubAccountPage extends StatefulWidget {
  const SubAccountPage({required this.state, super.key});

  final AppState state;

  @override
  State<SubAccountPage> createState() => _SubAccountPageState();
}

class _SubAccountPageState extends State<SubAccountPage> {
  bool _loading = false;
  List<SubAccountModel> _subAccounts = [];

  @override
  void initState() {
    super.initState();
    _loadSubAccounts();
  }

  Future<void> _loadSubAccounts() async {
    final userId = widget.state.loginUserId;
    if (!widget.state.isLoggedIn || widget.state.session == null || userId == null) return;
    setState(() => _loading = true);
    try {
      final list = await widget.state.api.loadSubAccounts(userId);
      if (mounted) setState(() => _subAccounts = list);
    } catch (e) {
      if (mounted) {
        showClientToast(
          context,
          '加载子账户失败：${clientErrorMessage(e)}',
          tone: ClientToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showCreateDialog() {
    if (_subAccounts.length >= _maxSubAccounts) {
      showClientToast(
        context,
        '子账号数量已达上限（最多 $_maxSubAccounts 个）',
        tone: ClientToastTone.warning,
      );
      return;
    }
    final nameController = TextEditingController();
    var permissions = 'TRADING';
    var creating = false;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final colors = Theme.of(dialogCtx).colorScheme;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(SurprisingTokens.radiusSm),
                side: BorderSide(color: colors.outline),
              ),
              title: const LText(
                '创建子账户',
                style: TextStyle(
                  fontSize: SurprisingTokens.textLg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    style: const TextStyle(fontSize: SurprisingTokens.textSm),
                    decoration: const InputDecoration(
                      labelText: '子账户名称',
                      hintText: '例如：量化网格 1 号',
                    ),
                  ),
                  const SizedBox(height: SurprisingTokens.space3),
                  SmallDropdown(
                    value: permissions,
                    values: const ['TRADING', 'READONLY', 'ALL'],
                    labelBuilder: (v) => switch (v) {
                      'TRADING' => '仅限交易与划转',
                      'READONLY' => '只读权限',
                      'ALL' => '完全权限',
                      _ => v,
                    },
                    onChanged: (v) => setDialogState(() => permissions = v),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const LText('取消'),
                ),
                FilledButton(
                  onPressed: creating
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final userId = widget.state.loginUserId;
                          if (name.isEmpty || userId == null) return;
                          final nav = Navigator.of(dialogCtx);
                          setDialogState(() => creating = true);
                          try {
                            await widget.state.api.createSubAccount(
                              userId,
                              subAccountName: name,
                              permissions: permissions,
                            );
                            if (mounted) {
                              nav.pop();
                              showClientToast(
                                this.context,
                                '子账户创建成功',
                                tone: ClientToastTone.success,
                              );
                              _loadSubAccounts();
                            }
                          } catch (e) {
                            if (mounted) {
                              showClientToast(
                                this.context,
                                clientErrorMessage(e),
                                tone: ClientToastTone.error,
                              );
                            }
                          } finally {
                            if (dialogCtx.mounted) {
                              setDialogState(() => creating = false);
                            }
                          }
                        },
                  child: LText(creating ? '创建中...' : '确定创建'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(nameController.dispose);
  }

  void _showTransferSheet(SubAccountModel subAccount, bool fromParentToSub) {
    final amountController = TextEditingController();
    var asset = 'USDT';
    var transferring = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final colors = Theme.of(sheetCtx).colorScheme;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                SurprisingTokens.space4,
                SurprisingTokens.space3,
                SurprisingTokens.space4,
                MediaQuery.viewInsetsOf(context).bottom +
                    SurprisingTokens.space6,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(
                        bottom: SurprisingTokens.space3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.outline,
                        borderRadius: BorderRadius.circular(
                          SurprisingTokens.radiusPill,
                        ),
                      ),
                    ),
                  ),
                  LText(
                    fromParentToSub ? '主账户 → 子账户划转' : '子账户 → 主账户划转',
                    style: const TextStyle(
                      fontSize: SurprisingTokens.textLg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: SurprisingTokens.space1),
                  LText(
                    '子账户：${subAccount.subAccountName} · 0 手续费即时到账',
                    style: TextStyle(
                      fontSize: SurprisingTokens.textXs,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: SurprisingTokens.space3),
                  SmallDropdown(
                    value: asset,
                    values: const ['USDT', 'USDC', 'BTC', 'ETH'],
                    labelBuilder: (v) => v,
                    onChanged: (v) => setSheetState(() => asset = v),
                  ),
                  const SizedBox(height: SurprisingTokens.space3),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(
                      fontSize: SurprisingTokens.textMd,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: '划转数量',
                      suffixText: asset,
                    ),
                  ),
                  const SizedBox(height: SurprisingTokens.space4),
                  SizedBox(
                    height: SurprisingTokens.controlLg,
                    child: FilledButton(
                      onPressed: transferring
                          ? null
                          : () async {
                              final userId = widget.state.loginUserId;
                              final rawAmount = amountController.text.trim();
                              if (userId == null || rawAmount.isEmpty) return;
                              final nav = Navigator.of(sheetCtx);
                              setSheetState(() => transferring = true);
                              try {
                                final scales =
                                    await widget.state.api.assetScales();
                                final units = exactAmountUnits(
                                  rawAmount,
                                  scales[asset] ?? '',
                                );
                                final res = await widget.state.api
                                    .transferSubAccount(
                                      userId,
                                      subUserId: subAccount.subUserId,
                                      fromParentToSub: fromParentToSub,
                                      asset: asset,
                                      amountUnits: units,
                                    );
                                if (mounted) {
                                  nav.pop();
                                  showClientToast(
                                    this.context,
                                    '划转成功（流水号：${res.transferId}）',
                                    tone: ClientToastTone.success,
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  showClientToast(
                                    this.context,
                                    clientErrorMessage(e),
                                    tone: ClientToastTone.error,
                                  );
                                }
                              } finally {
                                if (sheetCtx.mounted) {
                                  setSheetState(() => transferring = false);
                                }
                              }
                            },
                      child: LText(transferring ? '划转中...' : '确认划转'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(amountController.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final atLimit = _subAccounts.length >= _maxSubAccounts;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: LText(
          '子账户管理 (${_subAccounts.length}/$_maxSubAccounts)',
          style: const TextStyle(
            fontSize: SurprisingTokens.textLg,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: atLimit ? '已达子账号上限' : '创建子账户',
            icon: const Icon(Icons.add_rounded),
            onPressed: _showCreateDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _subAccounts.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.group_outlined,
                    size: 48,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: SurprisingTokens.space3),
                  LText(
                    '暂无子账户（最多可创建 $_maxSubAccounts 个）',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: SurprisingTokens.textMd,
                    ),
                  ),
                  const SizedBox(height: SurprisingTokens.space4),
                  FilledButton.icon(
                    onPressed: _showCreateDialog,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const LText('新建第一个子账户'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(SurprisingTokens.space4),
              itemCount: _subAccounts.length,
              itemBuilder: (context, index) {
                final acc = _subAccounts[index];
                final isFrozen = acc.status.toUpperCase() == 'FROZEN';
                final badgeColor = isFrozen ? tokens.warning : tokens.upBase;
                return Panel(
                  padding: const EdgeInsets.all(SurprisingTokens.space4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              acc.subAccountName,
                              style: const TextStyle(
                                fontSize: SurprisingTokens.textMd,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: SurprisingTokens.space2,
                              vertical: SurprisingTokens.spaceHalf,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(
                                SurprisingTokens.radiusXs,
                              ),
                            ),
                            child: LText(
                              formatSubAccountStatus(acc.status),
                              style: TextStyle(
                                fontSize: SurprisingTokens.text2xs,
                                fontWeight: FontWeight.w700,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: SurprisingTokens.space2),
                      LText(
                        '权限：${formatSubAccountPermissions(acc.permissions)}',
                        style: TextStyle(
                          fontSize: SurprisingTokens.textXs,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: SurprisingTokens.space3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: SurprisingTokens.controlMd,
                            child: OutlinedButton(
                              onPressed: isFrozen
                                  ? null
                                  : () => _showTransferSheet(acc, true),
                              child: const LText('转入'),
                            ),
                          ),
                          const SizedBox(width: SurprisingTokens.space2),
                          SizedBox(
                            height: SurprisingTokens.controlMd,
                            child: OutlinedButton(
                              onPressed: isFrozen
                                  ? null
                                  : () => _showTransferSheet(acc, false),
                              child: const LText('转出'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
