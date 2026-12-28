import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../core/database/app_database.dart';
import '../profile_controller.dart';

Future<void> showUnlockDialog(BuildContext context, Profile profile) {
  return showDialog<void>(
    context: context,
    builder: (_) => UnlockDialog(profile: profile),
  );
}

class UnlockDialog extends ConsumerStatefulWidget {
  final Profile profile;

  const UnlockDialog({super.key, required this.profile});

  @override
  ConsumerState<UnlockDialog> createState() => _UnlockDialogState();
}

class _UnlockDialogState extends ConsumerState<UnlockDialog> {
  final _pinCtrl = TextEditingController();
  final _recoveryCtrl = TextEditingController();

  bool _useRecoveryMode = false;
  bool _obscurePin = true;
  bool _biometricAvailable = false;
  String? _errorMessage;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _syncCountdownTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkBiometric();
    });
  }

  Future<void> _checkBiometric() async {
    final ctrl = ref.read(profileControllerProvider.notifier);
    final supported = await ctrl.isBiometricAvailable();
    if (!supported) return;
    final enabled = await ctrl.hasBiometricEnabled(widget.profile.id);
    if (!mounted) return;
    if (enabled) setState(() => _biometricAvailable = true);
  }

  Future<void> _submitBiometric() async {
    final ctrl = ref.read(profileControllerProvider.notifier);
    setState(() => _errorMessage = null);
    try {
      await ctrl.unlockWithBiometric(profileId: widget.profile.id);
      if (!mounted) return;
      final nav = Navigator.of(context);
      if (nav.canPop()) nav.pop();
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = context.l10n.profile_unlockBiometricFailed;
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pinCtrl.dispose();
    _recoveryCtrl.dispose();
    super.dispose();
  }

  void _syncCountdownTimer() {
    final isLocked = ref
        .read(profileControllerProvider)
        .isLockedOut(widget.profile.id);
    if (isLocked && _countdownTimer == null) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final stillLocked = ref
            .read(profileControllerProvider)
            .isLockedOut(widget.profile.id);
        if (!stillLocked) {
          _countdownTimer?.cancel();
          _countdownTimer = null;
          setState(() => _errorMessage = null);
        } else {
          setState(() {});
        }
      });
    } else if (!isLocked && _countdownTimer != null) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  Future<void> _submit() async {
    final ctrl = ref.read(profileControllerProvider.notifier);
    setState(() => _errorMessage = null);

    try {
      if (_useRecoveryMode) {
        await ctrl.unlockWithRecovery(
          profileId: widget.profile.id,
          recoveryCode: _recoveryCtrl.text,
        );
      } else {
        await ctrl.unlockWithPin(
          profileId: widget.profile.id,
          pin: _pinCtrl.text,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } on ProfileException catch (e) {
      if (!mounted) return;
      _syncCountdownTimer();
      setState(() => _errorMessage = e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = context.l10n.profile_unlockFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final isLockedOut = state.isLockedOut(widget.profile.id);
    final remaining = state.remainingLockout(widget.profile.id);
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    if (isLockedOut) {
      _syncCountdownTimer();
    }

    return AlertDialog(
      title: Text(l10n.profile_unlockTitle(widget.profile.name)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_useRecoveryMode && isLockedOut) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.profile_lockoutMessage(remaining.inSeconds + 1),
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_useRecoveryMode)
              TextField(
                controller: _recoveryCtrl,
                enabled: !state.busy,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: l10n.profile_recoveryCodeLabel,
                  hintText: 'XXXX-XXXX-XXXX-XXXX-...',
                  prefixIcon: const Icon(Icons.key_outlined),
                ),
              )
            else
              TextField(
                controller: _pinCtrl,
                enabled: !state.busy && !isLockedOut,
                autofocus: true,
                obscureText: _obscurePin,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onSubmitted: (_) {
                  if (!isLockedOut) _submit();
                },
                decoration: InputDecoration(
                  labelText: l10n.profile_pinLabel4Or6,
                  prefixIcon: const Icon(Icons.pin_outlined),
                  suffixIcon: IconButton(
                    tooltip: _obscurePin
                        ? l10n.a11y_show_pin
                        : l10n.a11y_hide_pin,
                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                    icon: Icon(
                      _obscurePin
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      semanticLabel: _obscurePin
                          ? l10n.a11y_show_pin
                          : l10n.a11y_hide_pin,
                    ),
                  ),
                ),
              ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(_errorMessage!, style: TextStyle(color: scheme.error)),
            ],
            if (_biometricAvailable && !_useRecoveryMode) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: state.busy ? null : _submitBiometric,
                icon: const Icon(Icons.fingerprint, semanticLabel: ''),
                label: Text(l10n.profile_useBiometric),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: state.busy
                    ? null
                    : () {
                        setState(() {
                          _useRecoveryMode = !_useRecoveryMode;
                          _errorMessage = null;
                        });
                      },
                child: Text(
                  _useRecoveryMode
                      ? l10n.profile_backToPin
                      : l10n.profile_useRecoveryCode,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: state.busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: (state.busy || (!_useRecoveryMode && isLockedOut))
              ? null
              : _submit,
          child: state.busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.profile_unlockButton),
        ),
      ],
    );
  }
}
