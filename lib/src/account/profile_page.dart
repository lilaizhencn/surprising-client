import '../i18n/client_messages.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../app_scope.dart';
import '../affiliate/affiliate_page.dart';
import '../app_state.dart';
import '../auth/auth_sheet.dart';
import '../ui/client_colors.dart';
import '../ui/client_components.dart';
import '../ui/theme_picker.dart';
import '../ui/language_picker.dart';
import 'security_sheet.dart';
import 'account_switch_sheet.dart';
import 'kyc_status.dart';
import 'vip_center_page.dart';
import 'sub_account_page.dart';
import 'proof_of_reserves_page.dart';
import '../kyc_application_page.dart';
import '../legal/legal_pages.dart';
import '../notification_settings_page.dart';
import '../ui/floating_toast.dart';
import '../ui/theme/tokens.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        PageHeader(
          title: clientLabel(context, '账户'),
          subtitle: state.isLoggedIn
              ? state.session!.user.name
              : clientLabel(context, '未登录'),
        ),
        if (state.isLoggedIn)
          KycExpirationBanner(
            profile: state.kycProfile,
            onResubmit: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => KycApplicationPage(state: state),
              ),
            ),
          ),
        Panel(
          child: Row(
            children: [
              const SparkleMark(size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            state.isLoggedIn
                                ? state.session!.user.name
                                : clientLabel(context, '游客'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        if (state.isLoggedIn) ...[
                          const SizedBox(width: 8),
                          _KycStatusPill(
  status: state.kycProfile['status']?.toString(),
),
                        ],
                      ],
                    ),
                    LText(
                      state.isLoggedIn
                          ? 'UID ${state.loginUserId} · ${state.session!.user.status}'
                          : '登录后同步订单、持仓和资产',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (state.isLoggedIn)
                IconButton.filledTonal(
                  onPressed: () async {
                    try {
                      await state.logout();
                    } catch (_) {
                      // Authentication owns the failure feedback and local lock.
                    }
                  },
                  icon: const Icon(Icons.logout),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: FilledButton(
                    onPressed: () => showAuthSheet(context),
                    child: const LText('登录'),
                  ),
                ),
            ],
          ),
        ),
        if (state.isLoggedIn) ...[
          const SizedBox(height: 8),
          _SocialBindingsCard(state: state),
        ],
        if (state.isLoggedIn)
          ListTile(
            leading: const Icon(Icons.switch_account_outlined),
            title: const LText('切换账户'),
            subtitle: Text(
              state.session!.isSubAccount
                  ? (state.session!.operatingAccount?.name ?? 'UID ${state.userId}')
                  : clientLabel(context, '主账号'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showAccountSwitchSheet(context, state),
          ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const LText('主题'),
                  subtitle: LText(state.clientTheme.label),
                  trailing: const Icon(Icons.palette_outlined),
                  onTap: () => showClientThemePicker(context),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const LText('语言 / Language'),
                subtitle: const LText('应用界面语言'),
                trailing: Semantics(
                  identifier: 'client.language.select',
                  child: SizedBox(
                    width: 120,
                    child: TextButton(
                      onPressed: () => showClientLanguagePicker(context),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.language.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.expand_more),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Panel(
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.policy_outlined),
              title: LText(
                clientText(state.language, '协议与隐私', 'Legal and privacy'),
              ),
              subtitle: LText(
                clientText(
                  state.language,
                  '用户协议、隐私政策及风险披露',
                  'Agreements, privacy and risk disclosures',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LegalCenterPage(),
                ),
              ),
            ),
          ),
        ),
        if (state.isLoggedIn) ...[
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.group_add_outlined),
                title: const LText('邀请返佣'),
                subtitle: const LText('邀请好友、团队贡献与返佣结算'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AffiliatePage(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.security,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
                title: const LText('安全中心'),
                subtitle: const LText('邮箱与手机绑定、密码、2FA、设备和 API 密钥'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showSecuritySheet(context),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined),
                title: LText(
                  clientText(state.language, '身份认证', 'Identity verification'),
                ),
                subtitle: LText(
                  clientText(
                    state.language,
                    '提交认证资料与查看审核结果',
                    'Submit documents and review verification status',
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _KycStatusPill(
  status: state.kycProfile['status']?.toString(),
),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => showSecuritySheet(context, kycOnly: true),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.workspace_premium_outlined, color: Color(0xFF00C6FF)),
                title: const LText('VIP 费率与权益中心'),
                subtitle: const LText('查看当前等级、费率折扣及近30天晋级进度'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => VipCenterPage(state: state),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.supervisor_account_outlined, color: Color(0xFF00E08F)),
                title: const LText('子账户管理'),
                subtitle: const LText('多策略子账户开通与零费率秒级内部划转'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubAccountPage(state: state),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.verified_user_outlined, color: Color(0xFF7B4397)),
                title: const LText('资产储备证明 (PoR)'),
                subtitle: const LText('全网负债 SHA-256 默克尔树与独立数学验真'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ProofOfReservesPage(state: state),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.fingerprint,
                color: ClientColors.warningFor(context),
              ),
              title: LText(
                state.biometricLoginEnabled ? '生物识别登录已启用' : '启用生物识别登录',
              ),
              subtitle: LText(
                state.biometricLoginEnabled
                    ? '下次打开 App 使用面容或指纹解锁'
                    : state.biometricLoginAvailable
                    ? '登录令牌只保存在系统安全存储中'
                    : '设备未检测到可用的生物识别能力',
              ),
              trailing: state.biometricLoginEnabled
                  ? OutlinedButton(
                      onPressed: state.biometricLoginUpdating
                          ? null
                          : () => unawaited(
                              _confirmDisableBiometric(context, state),
                            ),
                      child: LText(
                        state.biometricLoginUpdating ? '处理中…' : '关闭',
                      ),
                    )
                  : FilledButton.tonal(
                      onPressed:
                          state.biometricLoginAvailable &&
                              !state.biometricLoginUpdating
                          ? () => unawaited(state.enableBiometricLogin())
                          : null,
                      child: LText(
                        state.biometricLoginUpdating ? '处理中…' : '启用',
                      ),
                    ),
            ),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _confirmDisableBiometric(
    BuildContext context,
    AppState state,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const LText('关闭生物识别登录？'),
        content: const LText('关闭后，下次打开 App 将直接使用已保存的登录会话，不再要求面容或指纹解锁。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const LText('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const LText('确认关闭'),
          ),
        ],
      ),
    );
    if (confirmed == true) await state.disableBiometricLogin();
  }
}

class _KycStatusPill extends StatelessWidget {
  const _KycStatusPill({required this.status});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final normalized = (status ?? '').toUpperCase();
    final (label, color) = switch (normalized) {
      'APPROVED' || 'VERIFIED' => ('已认证', colors.tertiary),
      'PENDING' || 'IN_REVIEW' || 'SUBMITTED' => ('审核中', ClientColors.warningFor(context)),
      'REJECTED' || 'EXPIRED' => ('未通过', colors.error),
      _ => ('未认证', colors.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SurprisingTokens.space2,
        vertical: SurprisingTokens.spaceHalf,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(SurprisingTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: LText(
        label,
        style: TextStyle(
          fontSize: SurprisingTokens.text2xs,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _SocialBindingsCard extends StatefulWidget {
  const _SocialBindingsCard({required this.state});
  final AppState state;

  @override
  State<_SocialBindingsCard> createState() => _SocialBindingsCardState();
}

class _SocialBindingsCardState extends State<_SocialBindingsCard> {
  Map<String, Map<String, dynamic>> _bindings = {};
  bool _busy = false;
  int? _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = widget.state.session?.user.userId;
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant _SocialBindingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextOwner = widget.state.session?.user.userId;
    if (nextOwner != _ownerId) {
      _ownerId = nextOwner;
      _bindings = {};
      if (nextOwner != null) unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      final list = await widget.state.api.socialBindings();
      if (!mounted) return;
      setState(() {
        _bindings = {
          for (final item in list)
            (item['provider']?.toString() ?? '').toUpperCase(): item,
        };
      });
    } catch (_) {}
  }

  Future<void> _handleProviderTap(String provider, String label) async {
    if (_busy) return;
    final info = _bindings[provider];
    final bound = info?['bound'] == true;
    final configured = info?['configured'] != false;
    if (bound) {
      final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  info?['displayName']?.toString() ??
                      info?['username']?.toString() ??
                      '已绑定',
                ),
              ),
              if (provider == 'TELEGRAM')
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const LText('Telegram 通知设置'),
                  onTap: () => Navigator.pop(sheet, 'notify'),
                ),
              ListTile(
                leading: Icon(
                  Icons.link_off_rounded,
                  color: Theme.of(sheet).colorScheme.error,
                ),
                title: LText(
                  '解除绑定',
                  style: TextStyle(color: Theme.of(sheet).colorScheme.error),
                ),
                onTap: () => Navigator.pop(sheet, 'unbind'),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      if (action == 'notify') {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotificationSettingsPage(state: widget.state),
          ),
        );
      } else if (action == 'unbind') {
        setState(() => _busy = true);
        try {
          await widget.state.api.unbindSocialProvider(provider);
          await _load();
          if (mounted) showClientToast(context, '已解绑 $label');
        } catch (err) {
          if (mounted) {
            showClientToast(context, '$err', tone: ClientToastTone.error);
          }
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      }
      return;
    }

    if (!configured) {
      showClientToast(context, '$label 暂未配置，敬请期待');
      return;
    }

    setState(() => _busy = true);
    try {
      final started = await widget.state.api.startSocialBind(provider);
      final url = (started['deepLink'] ?? started['authorizeUrl'])?.toString();
      if (url != null && url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        if (mounted) {
          showClientToast(context, '请在外部页面完成 $label 授权后返回刷新');
        }
      } else if (provider == 'GOOGLE') {
        if (mounted) showSecuritySheet(context);
      }
    } catch (err) {
      if (mounted) {
        showClientToast(context, '$err', tone: ClientToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget item(String code, String label, Widget glyph) {
      final bound = _bindings[code]?['bound'] == true;
      return InkWell(
        borderRadius: BorderRadius.circular(SurprisingTokens.radiusSm),
        onTap: () => unawaited(_handleProviderTap(code, label)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: bound
                          ? colors.primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      border: Border.all(
                        color: bound ? colors.primary : colors.outlineVariant,
                        width: bound ? 1.5 : 1,
                      ),
                    ),
                    child: Center(child: glyph),
                  ),
                  if (bound)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.tertiary,
                          border: Border.all(color: colors.surfaceDim, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: SurprisingTokens.text2xs,
                  color: bound ? colors.primary : colors.onSurfaceVariant,
                  fontWeight: bound ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: LText(
                  '第三方账号与推送',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NotificationSettingsPage(state: widget.state),
                  ),
                ),
                child: const LText('通知设置'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              item(
                'GOOGLE',
                'Google',
                Image.asset(
                  'assets/branding/google-g.png',
                  width: 20,
                  height: 20,
                  excludeFromSemantics: true,
                ),
              ),
              item(
                'TELEGRAM',
                'Telegram',
                const Icon(Icons.send_rounded, size: 20, color: Color(0xFF26A5E4)),
              ),
              item(
                'X',
                'X',
                Text(
                  '𝕏',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
              item(
                'INSTAGRAM',
                'Instagram',
                const Icon(
                  Icons.camera_alt_outlined,
                  size: 20,
                  color: Color(0xFFE1306C),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
