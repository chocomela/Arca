import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arca/l10n/l10n.dart';

import '../../../core/theme/widgets/app_logo.dart';
import '../profile_controller.dart';

class CreateProfileScreen extends ConsumerStatefulWidget {
  final bool isFirstProfile;
  final String? titleOverride;
  final String? subtitleOverride;

  const CreateProfileScreen({
    super.key,
    this.isFirstProfile = false,
    this.titleOverride,
    this.subtitleOverride,
  });

  @override
  ConsumerState<CreateProfileScreen> createState() =>
      _CreateProfileScreenState();
}

class _CreateProfileScreenState extends ConsumerState<CreateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  final _businessNameCtrl = TextEditingController();
  final _taxIdCtrl = TextEditingController();

  String _profileType = 'personal';
  static const int _pinLength = 6;
  bool _obscurePin = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  bool _continuing = false;

  String? _errorMessage;
  int? _createdProfileId;
  String? _recoveryCode;
  bool _acknowledgedCopy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    _businessNameCtrl.dispose();
    _taxIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(profileControllerProvider.notifier)
          .createProfile(
            name: _nameCtrl.text.trim(),
            pin: _pinCtrl.text,
            profileType: _profileType,
            businessName: _profileType == 'business'
                ? _businessNameCtrl.text.trim()
                : null,
            taxId: _profileType == 'business' ? _taxIdCtrl.text.trim() : null,
            refreshList: !widget.isFirstProfile,
          );

      if (!mounted) return;
      _pinCtrl.clear();
      _confirmPinCtrl.clear();
      setState(() {
        _createdProfileId = result.profileId;
        _recoveryCode = result.recoveryCode;
        _acknowledgedCopy = false;
      });
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.userMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = context.l10n.profile_createFailed;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _copyRecoveryCode() async {
    final code = _recoveryCode;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.profile_recoveryCodeCopied)),
    );
  }

  Future<void> _continueToHome() async {
    final profileId = _createdProfileId;
    if (profileId == null || !_acknowledgedCopy || _continuing) return;

    setState(() {
      _continuing = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(profileControllerProvider.notifier)
          .activateCreatedSession(profileId);
      if (!mounted) return;
      if (!widget.isFirstProfile && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on ProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.userMessage);
    } finally {
      if (mounted) {
        setState(() => _continuing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showingRecovery = _recoveryCode != null;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return PopScope(
      canPop: !showingRecovery,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.isFirstProfile && !showingRecovery,
          title: Text(
            showingRecovery
                ? l10n.profile_recoveryCodeLabel
                : (widget.titleOverride ?? l10n.profile_newProfile),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: showingRecovery
                    ? _buildRecoveryStep(theme, scheme, l10n)
                    : _buildFormStep(theme, scheme, l10n),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormStep(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: AppLogo(size: widget.isFirstProfile ? 96 : 64)),
          const SizedBox(height: 16),
          Text(
            widget.subtitleOverride ?? l10n.profile_setupSubtitle,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Text(l10n.profile_profileType, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              ButtonSegment<String>(
                value: 'personal',
                icon: const Icon(Icons.person_outline, semanticLabel: ''),
                label: Text(l10n.profile_typePersonal),
              ),
              ButtonSegment<String>(
                value: 'business',
                icon: const Icon(Icons.storefront_outlined, semanticLabel: ''),
                label: Text(l10n.profile_typeBusiness),
              ),
            ],
            selected: {_profileType},
            onSelectionChanged: _submitting
                ? null
                : (selection) {
                    setState(() => _profileType = selection.first);
                  },
          ),
          if (_profileType == 'business') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _businessNameCtrl,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.profile_businessName,
                helperText: l10n.commonOptional,
                prefixIcon: const Icon(Icons.business_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _taxIdCtrl,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'RIF/NIT',
                helperText: l10n.commonOptional,
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.profile_businessFeatures,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 24),
          TextFormField(
            controller: _nameCtrl,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            maxLength: 40,
            enabled: !_submitting,
            decoration: InputDecoration(
              labelText: l10n.profile_profileNameLabel,
              hintText: l10n.profile_profileNameHint,
              prefixIcon: const Icon(Icons.person_outline),
            ),
            validator: (value) {
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) {
                return l10n.profile_nameRequired;
              }
              if (trimmed.length > 40) {
                return l10n.profile_nameTooLong;
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _pinCtrl,
            enabled: !_submitting,
            obscureText: _obscurePin,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            maxLength: _pinLength,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_pinLength),
            ],
            decoration: InputDecoration(
              labelText: l10n.profile_pinFieldLabel(_pinLength),
              prefixIcon: const Icon(Icons.pin_outlined),
              suffixIcon: IconButton(
                tooltip: _obscurePin ? l10n.a11y_show_pin : l10n.a11y_hide_pin,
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
            validator: (value) {
              final pin = value ?? '';
              if (pin.length != _pinLength) {
                return l10n.profile_pinLengthError(_pinLength);
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmPinCtrl,
            enabled: !_submitting,
            obscureText: _obscureConfirm,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            maxLength: _pinLength,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_pinLength),
            ],
            onFieldSubmitted: (_) => _submitForm(),
            decoration: InputDecoration(
              labelText: l10n.profile_confirmPin,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscureConfirm
                    ? l10n.a11y_show_pin
                    : l10n.a11y_hide_pin,
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  semanticLabel: _obscureConfirm
                      ? l10n.a11y_show_pin
                      : l10n.a11y_hide_pin,
                ),
              ),
            ),
            validator: (value) {
              if (value != _pinCtrl.text) {
                return l10n.profile_pinMismatch;
              }
              return null;
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _ErrorBanner(message: _errorMessage!),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _submitting ? null : _submitForm,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(
              _submitting
                  ? l10n.profile_creatingProfile
                  : l10n.profile_createProfileButton,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryStep(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.key_outlined, size: 48, color: scheme.primary),
        const SizedBox(height: 16),
        Text(
          l10n.profile_saveRecoveryCodeTitle,
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.tertiaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            l10n.profile_recoveryCodeWarning,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onTertiaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          elevation: 0,
          color: scheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              _recoveryCode!,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _copyRecoveryCode,
          icon: const Icon(Icons.copy_outlined, semanticLabel: ''),
          label: Text(l10n.profile_copyButton),
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          value: _acknowledgedCopy,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.profile_recoveryCodeConfirmed),
          onChanged: _continuing
              ? null
              : (checked) {
                  setState(() => _acknowledgedCopy = checked ?? false);
                },
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _ErrorBanner(message: _errorMessage!),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: (_acknowledgedCopy && !_continuing)
              ? _continueToHome
              : null,
          child: _continuing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.commonContinue),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}
