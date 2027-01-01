import 'package:material_ui/material_ui.dart';
import '../i18n/client_messages.dart';
import '../ui/theme/tokens.dart';

const kycStatuses = {
  'UNVERIFIED',
  'PENDING',
  'VERIFIED',
  'REJECTED',
  'EXPIRED',
};

bool kycExpired(Map<String, dynamic> profile, [DateTime? now]) {
  if (profile['status'] == 'EXPIRED') return true;
  final expiry = DateTime.tryParse('${profile['expiresAt'] ?? ''}');
  return profile['status'] == 'VERIFIED' &&
      expiry != null &&
      !expiry.isAfter(now ?? DateTime.now());
}

String kycStatusLabel(Map<String, dynamic> profile) {
  if (kycExpired(profile)) return '已过期，请重新认证';
  return const {
        'UNVERIFIED': '未认证',
        'PENDING': '审核中',
        'VERIFIED': '已通过',
        'REJECTED': '未通过，请补正材料',
        'EXPIRED': '已过期',
      }[profile['status']] ??
      (profile.isEmpty ? '未提交' : '状态暂不可用');
}

/// Solid-opaque KYC expiration guard banner matching Web's KycExpirationGuard.
class KycExpirationBanner extends StatelessWidget {
  const KycExpirationBanner({
    required this.profile,
    required this.onResubmit,
    super.key,
  });

  final Map<String, dynamic> profile;
  final VoidCallback onResubmit;

  @override
  Widget build(BuildContext context) {
    if (!kycExpired(profile)) return const SizedBox.shrink();
    final tokens = context.tokens;
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: SurprisingTokens.space3),
      padding: const EdgeInsets.all(SurprisingTokens.space3),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(SurprisingTokens.radiusSm),
        border: Border.all(color: tokens.warning.withValues(alpha: 0.72)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, color: tokens.warning, size: 20),
          const SizedBox(width: SurprisingTokens.space2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LText(
                  '身份认证已过期',
                  style: TextStyle(
                    fontSize: SurprisingTokens.textSm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: SurprisingTokens.space1),
                LText(
                  '为保障资金安全，请先重新提交身份认证信息，完成后即可恢复充值与提现功能。',
                  style: TextStyle(
                    fontSize: SurprisingTokens.textXs,
                    color: colors.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: SurprisingTokens.space2),
                SizedBox(
                  height: SurprisingTokens.controlMd,
                  child: FilledButton(
                    onPressed: onResubmit,
                    child: const LText('去重新认证'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
