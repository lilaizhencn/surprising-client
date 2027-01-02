import '../i18n/client_messages.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ui/theme/aetern_logo.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../models.dart';
import '../telegram_login.dart';
import '../google_login.dart';
import '../legal/legal_pages.dart';

class AuthSheet extends StatefulWidget {
  const AuthSheet({super.key});
  @override
  State<AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends State<AuthSheet> {
  final identifier = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  final invitation = TextEditingController();
  final codes = <String, String>{};
  String mode = 'login';
  bool phone = false;
  bool busy = false;
  bool showPassword = false;
  String? message;
  GoogleLoginConfig? googleConfig;
  bool googleConfigFailed = false;
  bool googleBusy = false;
  int googleAttempt = 0;
  bool telegramEnabled = false;
  bool telegramBusy = false;
  int telegramAttempt = 0;
  bool checkedMethods = false;
  bool legalReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (checkedMethods) return;
    checkedMethods = true;
    invitation.text = AppScope.of(context).pendingInvitationCode ?? "";
    final api = AppScope.of(context).api;
    unawaited(loadGoogleConfig());
    unawaited(
      api
          .get('/api/v1/auth/telegram/config')
          .then((config) {
            if (mounted) {
              setState(() => telegramEnabled = config['enabled'] == true);
            }
          })
          .catchError((Object _) {}),
    );
  }

  Future<void> loadGoogleConfig() async {
    final api = AppScope.of(context).api;
    setState(() => googleConfigFailed = false);
    try {
      final config = await api.get('/api/v1/auth/google/config');
      if (mounted) {
        setState(() => googleConfig = GoogleLoginConfig.fromJson(config));
      }
    } catch (_) {
      if (mounted) setState(() => googleConfigFailed = true);
    }
  }

  Future<void> telegramLogin(AppState state) async {
    if (busy || !legalReady) return;
    final attempt = ++telegramAttempt;
    final initialSession = state.session;
    setState(() {
      busy = true;
      telegramBusy = true;
      message = null;
    });
    await state.loginTelegram(
      () => signInWithTelegram(
        api: state.api,
        store: state.telegramLoginStore,
        openBrowser: (url) =>
            launchUrl(url, mode: LaunchMode.externalApplication),
        cancelled: () =>
            !mounted ||
            telegramAttempt != attempt ||
            state.session != initialSession,
      ),
    );
    if (!mounted || telegramAttempt != attempt) return;
    setState(() {
      busy = false;
      telegramBusy = false;
      message = state.lastError;
      password.clear();
    });
    if (state.isLoggedIn) Navigator.pop(context);
  }

  Future<void> googleLogin(AppState state) async {
    final config = googleConfig;
    if (busy || !legalReady || config == null || !config.enabled) return;
    final attempt = ++googleAttempt;
    final initialSession = state.session;
    setState(() {
      busy = true;
      googleBusy = true;
      message = null;
    });
    await state.loginGoogle(
      () => signInWithGoogle(
        api: state.api,
        config: config,
        inviteCode: invitation.text,
        cancelled: () =>
            !mounted ||
            googleAttempt != attempt ||
            state.session != initialSession,
      ),
    );
    if (!mounted || googleAttempt != attempt) return;
    setState(() {
      busy = false;
      googleBusy = false;
      message = state.lastError;
      password.clear();
    });
    if (state.isLoggedIn) Navigator.pop(context);
  }

  @override
  void dispose() {
    ++telegramAttempt;
    ++googleAttempt;
    identifier.dispose();
    password.dispose();
    code.dispose();
    invitation.dispose();
    super.dispose();
  }

  Future<void> _startSocialOAuth(
    AppState state,
    String provider,
    String label,
  ) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final providers = await state.api.socialAuthProviders();
      final enabled = asMap(providers[provider])['enabled'] == true;
      if (!enabled) {
        if (mounted) setState(() => message = '$label 登录暂未配置。');
        return;
      }
      final started = await state.api.startSocialAuth(
        provider,
        inviteCode: invitation.text.trim(),
      );
      final authUrl = asString(started['authorizationUrl']);
      final flowId = asString(started['flowId']);
      final verifier = asString(started['verifier']);
      if (authUrl.isEmpty || flowId.isEmpty || verifier.isEmpty) {
        if (mounted) setState(() => message = '$label 授权发起失败，请重试。');
        return;
      }
      await launchUrl(Uri.parse(authUrl), mode: LaunchMode.externalApplication);
      final deadline = DateTime.now().add(const Duration(minutes: 3));
      while (mounted && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        final result = await state.api.completeSocialAuth(
          provider,
          flowId: flowId,
          verifier: verifier,
        );
        if (result['pending'] == true) continue;
        if (result['user'] != null || result['accessToken'] != null) {
          await state.refreshPrivateData();
          if (mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
          return;
        }
      }
      if (mounted) setState(() => message = '$label 授权已超时，请重试。');
    } catch (err) {
      if (mounted) setState(() => message = '$label 登录失败：$err');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit(AppState state) async {
    if (busy) return;
    if (['login', 'register'].contains(mode) && !legalReady) {
      setState(() => message = '请先阅读并确认用户协议及隐私政策');
      return;
    }
    final challenge = state.pendingLoginChallenge;
    final needsPassword =
        ['login', 'register', 'reset'].contains(mode) && challenge == null;
    if (challenge == null &&
            mode != 'verify' &&
            identifier.text.trim().isEmpty ||
        needsPassword && password.text.isEmpty ||
        ['verify', 'reset'].contains(mode) && code.text.trim().isEmpty) {
      setState(() => message = '请填写所有必填信息');
      return;
    }
    if (challenge != null &&
        (challenge.expired ||
            challenge.methods.any(
              (m) => !RegExp(
                r'^\d{6}$',
              ).hasMatch(codes[asString(m['type'])] ?? ''),
            ))) {
      setState(
        () => message = challenge.expired ? '验证已过期，请返回登录' : '请输入全部六位验证码',
      );
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    var close = false;
    var clearCredentials = false;
    var next = mode;
    if (challenge != null) {
      await state.verifyLogin({
        for (final entry in codes.entries)
          switch (entry.key) {
            'EMAIL' => 'emailCode',
            'PHONE' => 'phoneCode',
            _ => 'totpCode',
          }: entry.value,
      });
      if (state.pendingVerificationSession != null) next = 'verify';
      close = state.isLoggedIn;
    } else if (mode == 'forgot') {
      if (await state.requestPasswordReset(identifier.text)) next = 'reset';
    } else if (mode == 'reset') {
      if (await state.resetPassword(
        identifier: identifier.text,
        code: code.text,
        newPassword: password.text,
      )) {
        next = 'login';
        clearCredentials = true;
      }
    } else if (mode == 'verify') {
      close = await state.verifyPendingEmail(code.text);
    } else {
      if (mode == 'register') {
        await state.register(
          identifier.text,
          password.text,
          phone: phone,
          inviteCode: invitation.text,
        );
      } else {
        await state.login(identifier.text, password.text);
      }
      if (state.pendingVerificationSession != null) next = 'verify';
      if (state.pendingLoginChallenge != null) clearCredentials = true;
      close = state.isLoggedIn;
    }
    if (!mounted) return;
    if (clearCredentials) {
      password.clear();
      code.clear();
    }
    setState(() {
      busy = false;
      mode = next;
      message = state.lastError ?? state.lastNotice;
    });
    if (close) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final challenge = state.pendingLoginChallenge;
    final title = challenge != null
        ? '安全验证'
        : switch (mode) {
            'register' => '注册账户',
            'forgot' => '找回密码',
            'reset' => '设置新密码',
            'verify' => '验证邮箱',
            _ => '登录账户',
          };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: AeternBrandLockup(markSize: 28, fontSize: 18),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: clientLabel(context, '关闭'),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LText(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 20),
            if (challenge != null) ...[
              const LText('输入所有要求的验证码以完成登录'),
              for (final method in challenge.methods)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: (v) => codes[asString(method['type'])] = v,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: clientLabel(context, switch (method['type']) {
                        'EMAIL' => '邮箱验证码',
                        'PHONE' => '短信验证码',
                        _ => '身份验证器验证码',
                      }),
                      helperText: nullableString(method['destination']),
                    ),
                  ),
                ),
            ] else ...[
              if (mode == 'register') ...[
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: LText('邮箱')),
                    ButtonSegment(value: true, label: LText('手机号')),
                  ],
                  selected: {phone},
                  onSelectionChanged: busy
                      ? null
                      : (v) => setState(() => phone = v.first),
                ),
                const SizedBox(height: 16),
              ],
              if (mode != 'verify')
                TextField(
                  controller: identifier,
                  enabled: !busy,
                  keyboardType: mode == 'register' && phone
                      ? TextInputType.phone
                      : TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: clientLabel(
                      context,
                      mode == 'login'
                          ? '邮箱或手机号'
                          : phone && mode == 'register'
                          ? '国际手机号'
                          : '邮箱',
                    ),
                  ),
                ),
              if (['login', 'register', 'reset'].contains(mode)) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: password,
                  enabled: !busy,
                  obscureText: !showPassword,
                  autofillHints: [
                    mode == 'login'
                        ? AutofillHints.password
                        : AutofillHints.newPassword,
                  ],
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: clientLabel(
                      context,
                      mode == 'reset' ? '新密码' : '密码',
                    ),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: IconButton(
                        tooltip: clientLabel(
                          context,
                          showPassword ? '隐藏密码' : '显示密码',
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          side: BorderSide.none,
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(36, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        iconSize: 20,
                        onPressed: () =>
                            setState(() => showPassword = !showPassword),
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  onSubmitted: (_) => submit(state),
                ),
              ],
              if (mode == 'register') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: invitation,
                  enabled: !busy,
                  maxLength: 64,
                  decoration: InputDecoration(
                    labelText: clientLabel(context, '邀请码（选填）'),
                    border: OutlineInputBorder(),
                    helperText: clientLabel(
                      context,
                      '普通邀请码用于建立邀请归属，符合条件的手续费将自动参与返佣核算。',
                    ),
                    helperMaxLines: 3,
                  ),
                ),
              ],
              if (['verify', 'reset'].contains(mode)) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: code,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  decoration: InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: clientLabel(context, '邮箱验证码'),
                  ),
                ),
              ],
            ],
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: LText(message!, key: const ValueKey('auth-message')),
              ),
            const SizedBox(height: 20),
            if (['login', 'register'].contains(mode)) ...[
              LegalReview(
                disabled: busy,
                onReady: (value) {
                  if (mounted) setState(() => legalReady = value);
                },
              ),
              const SizedBox(height: 14),
            ],
            FilledButton(
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed:
                  busy || ['login', 'register'].contains(mode) && !legalReady
                  ? null
                  : () => submit(state),
              child: LText(
                busy
                    ? '处理中…'
                    : challenge != null
                    ? '确认验证'
                    : switch (mode) {
                        'forgot' => '发送验证码',
                        'reset' => '更新密码',
                        'verify' => '完成邮箱验证',
                        'register' => '创建账户',
                        _ => '登录',
                      },
              ),
            ),
            if (challenge == null && ['login', 'register'].contains(mode)) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: LText(
                      '第三方登录',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SocialCircleButton(
                    key: const ValueKey('google-login'),
                    tooltip: 'Google',
                    enabled: !busy && legalReady && googleConfig?.enabled == true,
                    loading: googleBusy,
                    onTap: () => googleLogin(state),
                    child: Image.asset(
                      'assets/branding/google-g.png',
                      width: 20,
                      height: 20,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 16),
                  _SocialCircleButton(
                    key: const ValueKey('telegram-login'),
                    tooltip: 'Telegram',
                    enabled:
                        telegramBusy || (!busy && legalReady && telegramEnabled),
                    loading: telegramBusy,
                    onTap: telegramBusy
                        ? () => setState(() {
                            ++telegramAttempt;
                            telegramBusy = false;
                            busy = false;
                          })
                        : () => telegramLogin(state),
                    child: const Icon(
                      Icons.send_rounded,
                      size: 20,
                      color: Color(0xFF26A5E4),
                    ),
                  ),
                  const SizedBox(width: 16),
                  _SocialCircleButton(
                    key: const ValueKey('x-login'),
                    tooltip: 'X',
                    enabled: !busy && legalReady,
                    loading: false,
                    onTap: () => unawaited(_startSocialOAuth(state, 'x', 'X')),
                    child: Text(
                      '𝕏',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  _SocialCircleButton(
                    key: const ValueKey('instagram-login'),
                    tooltip: 'Instagram',
                    enabled: !busy && legalReady,
                    loading: false,
                    onTap: () => unawaited(
                      _startSocialOAuth(state, 'instagram', 'Instagram'),
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      size: 20,
                      color: Color(0xFFE1306C),
                    ),
                  ),
                ],
              ),
              if (googleConfigFailed)
                TextButton(
                  onPressed: busy ? null : loadGoogleConfig,
                  child: const LText('重试 Google 登录选项'),
                ),
            ],
            if (mode == 'reset')
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        await state.requestPasswordReset(identifier.text.trim());
                        if (mounted) {
                          setState(() {
                            busy = false;
                            message = state.lastError ?? '验证码已重新发送，请查收邮箱。';
                          });
                        }
                      },
                child: const LText('重新发送验证码'),
              ),
            if (mode == 'verify')
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        await state.resendPendingEmail();
                        if (mounted) {
                          setState(() {
                            busy = false;
                            message = state.lastError ?? state.lastNotice;
                          });
                        }
                      },
                child: const LText('重新发送验证码'),
              ),
            if (mode == 'login' && challenge == null) ...[
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        mode = 'forgot';
                        message = null;
                        password.clear();
                      }),
                child: const LText('忘记密码？'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        mode = 'register';
                        message = null;
                      }),
                child: const LText('没有账户，去注册'),
              ),
              if (state.pendingBiometricSession != null)
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() => busy = true);
                          final ok = await state.unlockBiometricSession();
                          if (!context.mounted) return;
                          setState(() {
                            busy = false;
                            message =
                                state.biometricUnlockError ?? state.lastError;
                          });
                          if (ok) Navigator.pop(context);
                        },
                  icon: const Icon(Icons.fingerprint),
                  label: const LText('使用生物识别登录'),
                ),
            ] else
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        state.pendingLoginChallenge = null;
                        mode = 'login';
                        codes.clear();
                        code.clear();
                        password.clear();
                        message = null;
                      }),
                child: const LText('返回登录'),
              ),
          ],
        ),
      ),
    );
  }
}

void showAuthSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        AppScope(notifier: AppScope.of(context), child: const AuthSheet()),
  );
}

class _SocialCircleButton extends StatelessWidget {
  const _SocialCircleButton({
    super.key,
    required this.tooltip,
    required this.enabled,
    required this.loading,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.42,
        child: Material(
          color: Colors.transparent,
          shape: CircleBorder(
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: loading
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.primary,
                        ),
                      )
                    : child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
