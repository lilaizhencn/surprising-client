import 'package:material_ui/material_ui.dart';
import 'app_state.dart';
import 'i18n/client_messages.dart';
import 'models.dart';
import 'ui/theme/tokens.dart';

/// 通知设置页面 (暗黑科技风毛玻璃风格)
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({required this.state, super.key});
  final AppState state;

  @override
  State<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  NotificationPreferences? _prefs;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await widget.state.api.getNotificationPreferences();
      if (!mounted) return;
      setState(() {
        _prefs = NotificationPreferences.fromJson(raw);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '加载通知偏好失败，请稍后重试';
        _loading = false;
      });
    }
  }

  Future<void> _savePreferences(NotificationPreferences next) async {
    setState(() {
      _prefs = next;
      _saving = true;
      _error = null;
    });
    try {
      final raw = await widget.state.api.updateNotificationPreferences(next.toJson());
      if (!mounted) return;
      setState(() {
        _prefs = NotificationPreferences.fromJson(raw);
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('通知偏好设置已更新'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '保存设置失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colors.surfaceDim,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const LText('通知设置'),
        actions: [
          if (_saving)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _prefs == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Color(0xFFFF5555))),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadPreferences,
              child: const LText('重试'),
            ),
          ],
        ),
      );
    }

    final p = _prefs ?? NotificationPreferences.defaults();

    return RefreshIndicator(
      onRefresh: _loadPreferences,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _buildSectionHeader('行情预警 (Market Alerts)'),
          _buildGlassCard(
            children: [
              _buildSwitchRow(
                title: '行情异动大变动推送',
                subtitle: '币对短时间内急涨急跌或剧烈波动时及时通知',
                value: p.marketVolatilityPush,
                onChanged: (val) => _savePreferences(p.copyWith(marketVolatilityPush: val)),
              ),
              if (p.marketVolatilityPush) ...[
                Divider(color: Theme.of(context).dividerColor, height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '波动阈值触发点',
                            style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 14),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00C6FF), Color(0xFF7B4397)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '±${p.marketVolatilityThresholdPct.toStringAsFixed(1)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Theme.of(context).colorScheme.primary,
                          inactiveTrackColor: Theme.of(context).dividerColor,
                          thumbColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        child: Slider(
                          value: p.marketVolatilityThresholdPct.clamp(1.0, 30.0),
                          min: 1.0,
                          max: 30.0,
                          divisions: 29,
                          onChanged: (v) {
                            setState(() {
                              _prefs = p.copyWith(marketVolatilityThresholdPct: v);
                            });
                          },
                          onChangeEnd: (v) {
                            _savePreferences(p.copyWith(marketVolatilityThresholdPct: v));
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 16),
          _buildSectionHeader('账户与安全 (Security & Auth)'),
          _buildGlassCard(
            children: [
              _buildSwitchRow(
                title: '新设备 / 异地登录提醒',
                subtitle: '检测到其他设备或陌生 IP 登录时即刻警报',
                value: p.securityLoginPush,
                onChanged: (val) => _savePreferences(p.copyWith(securityLoginPush: val)),
              ),
              Divider(color: Theme.of(context).dividerColor, height: 1),
              _buildSwitchRow(
                title: '安全邮件通知',
                subtitle: '同步向注册邮箱发送登录验证与安全日志',
                value: p.securityLoginEmail,
                onChanged: (val) => _savePreferences(p.copyWith(securityLoginEmail: val)),
              ),
            ],
          ),

          const SizedBox(height: 16),
          _buildSectionHeader('交易执行与风险 (Trade & Risk)'),
          _buildGlassCard(
            children: [
              _buildSwitchRow(
                title: '订单撮合成交推送',
                subtitle: '限价单/市价单部分成交或全部成交通知',
                value: p.tradingFillPush,
                onChanged: (val) => _savePreferences(p.copyWith(tradingFillPush: val)),
              ),
              Divider(color: Theme.of(context).dividerColor, height: 1),
              _buildSwitchRow(
                title: '强平与爆仓预警',
                subtitle: '合约保证金率不足或触发强平前极度重要风险预警',
                value: p.liquidationRiskPush,
                onChanged: (val) => _savePreferences(p.copyWith(liquidationRiskPush: val)),
              ),
            ],
          ),

          const SizedBox(height: 16),
          _buildSectionHeader('资产与 C2C (Wallet & OTC)'),
          _buildGlassCard(
            children: [
              _buildSwitchRow(
                title: '链上充值提现确认',
                subtitle: '入金确认及提现打包广播与出账进度提醒',
                value: p.assetTransferPush,
                onChanged: (val) => _savePreferences(p.copyWith(assetTransferPush: val)),
              ),
              Divider(color: Theme.of(context).dividerColor, height: 1),
              _buildSwitchRow(
                title: 'C2C 订单状态更新',
                subtitle: '买家付款、卖家放币及聊天消息即时推送',
                value: p.c2cOrderPush,
                onChanged: (val) => _savePreferences(p.copyWith(c2cOrderPush: val)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionHeader('Telegram 推送通知 (Telegram Bot)'),
          _buildGlassCard(
            children: [
              _buildSwitchRow(
                title: '启用 Telegram 通知',
                subtitle: '开启后将在 Telegram 实时接收以下勾选的交易与安全提醒',
                value: p.telegramEnabled,
                onChanged: (val) => _savePreferences(p.copyWith(telegramEnabled: val)),
              ),
              if (p.telegramEnabled) ...[
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '安全与登录提醒',
                  subtitle: '异地登录、修改密码与敏感操作实时告警',
                  value: p.telegramSecurityAlert,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramSecurityAlert: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '充提与资金变动',
                  subtitle: '链上充值入账、提现审核与划转通知',
                  value: p.telegramAssetTransfer,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramAssetTransfer: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '强平与保证金预警',
                  subtitle: '合约风险率过高或触发强平前高优先级推送',
                  value: p.telegramLiquidationRisk,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramLiquidationRisk: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '成交与委托动态',
                  subtitle: '现货/合约订单成交通知',
                  value: p.telegramTradingFill,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramTradingFill: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: 'C2C 订单动态',
                  subtitle: '买家标记付款、卖家放币与申诉提醒',
                  value: p.telegramC2cOrder,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramC2cOrder: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '行情异动提醒',
                  subtitle: '主流币对剧烈波动触发提醒',
                  value: p.telegramMarketVolatility,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramMarketVolatility: val)),
                ),
                Divider(color: Theme.of(context).dividerColor, height: 1),
                _buildSwitchRow(
                  title: '身份认证进度',
                  subtitle: 'KYC 审核通过或驳回结果推送',
                  value: p.telegramKycStatus,
                  onChanged: (val) => _savePreferences(p.copyWith(telegramKycStatus: val)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          color: colors.onSurfaceVariant,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildGlassCard({required List<Widget> children}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(SurprisingTokens.radiusSm),
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeThumbColor: colors.primary,
            activeTrackColor: colors.primary.withValues(alpha: 0.3),
            inactiveThumbColor: colors.onSurfaceVariant,
            inactiveTrackColor: colors.outlineVariant.withValues(alpha: 0.4),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
