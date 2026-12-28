import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/widgets/app_card.dart';
import '../../../core/theme/widgets/app_logo.dart';
import '../profile_controller.dart';
import 'create_profile_screen.dart';
import 'unlock_dialog.dart';

class ProfilePickerScreen extends ConsumerStatefulWidget {
  const ProfilePickerScreen({super.key});

  @override
  ConsumerState<ProfilePickerScreen> createState() =>
      _ProfilePickerScreenState();
}

class _ProfilePickerScreenState extends ConsumerState<ProfilePickerScreen> {
  static final DateFormat _lastUsedFormat = DateFormat.yMMMd('es_VE').add_Hm();
  Timer? _lockoutTicker;

  @override
  void dispose() {
    _lockoutTicker?.cancel();
    super.dispose();
  }

  void _syncLockoutTicker(ProfileControllerState state) {
    final now = DateTime.now();
    final anyLocked = state.profiles.any(
      (profile) => state.isLockedOut(profile.id, now: now),
    );

    if (anyLocked && _lockoutTicker == null) {
      _lockoutTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final current = ref.read(profileControllerProvider);
        final currentNow = DateTime.now();
        final stillAnyLocked = current.profiles.any(
          (p) => current.isLockedOut(p.id, now: currentNow),
        );
        if (!stillAnyLocked) {
          _lockoutTicker?.cancel();
          _lockoutTicker = null;
        }
        setState(() {});
      });
    } else if (!anyLocked && _lockoutTicker != null) {
      _lockoutTicker?.cancel();
      _lockoutTicker = null;
    }
  }

  String _formatCountdown(Duration duration) {
    final totalSeconds = duration.inSeconds + 1;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _openCreateProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const CreateProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    _syncLockoutTicker(state);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final profiles = state.profiles;
    final canCreate =
        profiles.length < ProfileController.maxProfiles && !state.busy;
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profile_pickerTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
                  child: Center(child: AppLogo(size: 80)),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: profiles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final profile = profiles[index];
                      final locked = state.isLockedOut(profile.id, now: now);
                      final remaining = state.remainingLockout(
                        profile.id,
                        now: now,
                      );
                      final initial = profile.name.trim().isEmpty
                          ? '?'
                          : profile.name.trim()[0].toUpperCase();

                      final subtitleText = locked
                          ? l10n.profile_lockedWait(_formatCountdown(remaining))
                          : (profile.lastUsedAt != null
                                ? l10n.profile_lastUsed(
                                    _lastUsedFormat.format(
                                      profile.lastUsedAt!.toLocal(),
                                    ),
                                  )
                                : l10n.profile_noRecentUse);

                      return AppCard(
                        padding: EdgeInsets.zero,
                        borderSide: BorderSide(
                          color: locked
                              ? scheme.error.withValues(alpha: 0.5)
                              : scheme.outlineVariant,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: locked
                                ? scheme.errorContainer
                                : scheme.primaryContainer,
                            foregroundColor: locked
                                ? scheme.onErrorContainer
                                : scheme.onPrimaryContainer,
                            child: Text(initial),
                          ),
                          title: Text(
                            profile.name,
                            style: theme.textTheme.titleMedium,
                          ),
                          subtitle: Text(
                            subtitleText,
                            style: locked
                                ? TextStyle(color: scheme.error)
                                : null,
                          ),
                          trailing: Icon(
                            locked
                                ? Icons.lock_clock_outlined
                                : Icons.lock_outline,
                            color: locked ? scheme.error : null,
                          ),
                          onTap: () => showUnlockDialog(context, profile),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (profiles.length >= ProfileController.maxProfiles)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            l10n.profile_maxProfilesReached(
                              ProfileController.maxProfiles,
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      FilledButton.icon(
                        onPressed: canCreate ? _openCreateProfile : null,
                        icon: const Icon(
                          Icons.person_add_alt_1_outlined,
                          semanticLabel: '',
                        ),
                        label: Text(l10n.profile_newProfile),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
