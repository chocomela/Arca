import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arca/l10n/l10n.dart';

import 'create_profile_screen.dart';

class CreateFirstProfileScreen extends ConsumerWidget {
  const CreateFirstProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return CreateProfileScreen(
      isFirstProfile: true,
      titleOverride: l10n.profile_welcomeTitle,
      subtitleOverride: l10n.profile_firstProfileSubtitle,
    );
  }
}
