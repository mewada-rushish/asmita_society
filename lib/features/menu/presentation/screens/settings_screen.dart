import 'package:asmita_society/features/menu/bloc/preferences_bloc.dart';
import 'package:asmita_society/features/menu/bloc/preferences_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:asmita_society/core/widgets/app_skeleton.dart';
import 'package:asmita_society/core/widgets/asmita_animated_refresh.dart';
import 'package:asmita_society/core/widgets/asmita_sub_header.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:asmita_society/core/widgets/asmita_toast.dart';
import 'package:asmita_society/features/menu/presentation/screens/privacy_policy_screen.dart';
import 'package:asmita_society/core/di/injection_container.dart' as di;
import 'package:asmita_society/features/auth/data/repositories/auth_repository.dart';
import 'package:asmita_society/features/auth/bloc/auth_bloc.dart';
import 'package:asmita_society/features/auth/bloc/auth_event.dart';
import 'package:asmita_society/core/widgets/asmita_dialog.dart';
import 'package:asmita_society/core/constants/design_system.dart';
import 'package:asmita_society/l10n/app_localizations.dart';
import 'package:asmita_society/features/menu/presentation/providers/preferences_provider.dart';
import 'package:local_auth/local_auth.dart';
import 'package:just_audio/just_audio.dart';
import 'package:asmita_society/core/services/permission_manager_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final prefsState = ref.watch(preferencesProvider);

    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            AsmitaSubHeader(title: l10n.settings),
            Expanded(
              child: prefsState.when(
                data: (prefs) {
                  if (prefs == null) return const Center(child: Text('Failed to load preferences'));
                  return CustomScrollView(
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    slivers: [
                      AsmitaAnimatedRefresh(
                        onRefresh: () async {
                          ref.invalidate(preferencesProvider);
                          await ref.read(preferencesProvider.future);
                        },
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList.list(
                          children: [
                            _buildSectionTitle(context, textTheme, 'Notifications'),
                            const SizedBox(height: 12),
                            _buildSettingsCard(
                              context,
                              children: [
                          _buildToggleRow(
                            context,
                            textTheme, 
                            Icons.notifications_active_rounded, 
                            'Push Notifications', 
                            prefs.pushNotifications, 
                            true,
                            (val) => ref.read(preferencesProvider.notifier).updatePreference(pushNotifications: val)
                          ),
                          _buildToggleRow(
                            context,
                            textTheme, 
                            Icons.email_rounded, 
                            'Email Alerts', 
                            prefs.emailAlerts, 
                            true,
                            (val) => ref.read(preferencesProvider.notifier).updatePreference(emailAlerts: val)
                          ),
                          _buildActionRow(
                            context,
                            textTheme,
                            Icons.layers_rounded,
                            'Background Overlay & Alert',
                            'Configure',
                            true,
                            () => PermissionManagerService.showPermissionSetupDialog(
                              context,
                              directToSettingsOnIOS: true,
                              force: true,
                            ),
                          ),
                          _buildActionRow(
                            context,
                            textTheme,
                            Icons.notification_important_rounded,
                            'Approval Alert Sound',
                            prefs.approvalSound == 'asmita_alert_2' ? 'Alert 2' : 'Default',
                            true,
                            () => _showApprovalSoundPicker(context, ref, prefs.approvalSound),
                          ),
                          _buildActionRow(
                            context,
                            textTheme,
                            Icons.volume_up_rounded,
                            'Notification Sound',
                            prefs.notificationSound == 'asmita_notification_2' ? 'Sound 2' : 'Default',
                            false,
                            () => _showNotificationSoundPicker(context, ref, prefs.notificationSound),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      _buildSectionTitle(context, textTheme, 'Preferences'),
                      const SizedBox(height: 12),
                      _buildSettingsCard(
                        context,
                        children: [
                          _buildActionRow(context, textTheme, Icons.language_rounded, l10n.language, prefs.language, true, () {
                            _showLanguagePicker(context, ref, prefs.language);
                          }),
                          _buildActionRow(context, textTheme, Icons.dark_mode_rounded, l10n.theme, prefs.appTheme, false, () {
                            _showThemePicker(context, ref, prefs.appTheme);
                          }),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      _buildSectionTitle(context, textTheme, 'Security'),
                      const SizedBox(height: 12),
                      _buildSettingsCard(
                        context,
                        children: [
                          _buildActionRow(context, textTheme, Icons.lock_rounded, l10n.changePassword, '', true, () {
                            _showChangePasswordDialog(context);
                          }),
                          _buildToggleRow(
                            context,
                            textTheme, 
                            Icons.fingerprint_rounded, 
                            'Biometric Login', 
                            prefs.biometricLogin, 
                            false,
                            (val) async {
                              final auth = LocalAuthentication();
                              final canCheck = await auth.canCheckBiometrics;
                              final isSupported = await auth.isDeviceSupported();
                              if (val && !canCheck && !isSupported) {
                                if (context.mounted) {
                                  AsmitaToast.show(
                                    context,
                                    message: 'Your device does not support screen lock or biometrics.',
                                    type: AsmitaToastType.error,
                                  );
                                }
                                return;
                              }

                              if (canCheck || isSupported) {
                                try {
                                  final didAuth = await auth.authenticate(
                                    localizedReason: val
                                        ? 'Authenticate to enable biometric lock'
                                        : 'Authenticate to disable biometric lock',
                                    options: const AuthenticationOptions(
                                      stickyAuth: true,
                                      biometricOnly: false,
                                    ),
                                  );
                                  if (!didAuth) {
                                    if (context.mounted) {
                                      AsmitaToast.show(
                                        context,
                                        message: 'Authentication cancelled.',
                                        type: AsmitaToastType.info,
                                      );
                                    }
                                    return;
                                  }
                                } catch (_) {
                                  if (context.mounted) {
                                    AsmitaToast.show(
                                      context,
                                      message: 'Biometric verification failed. Please try again.',
                                      type: AsmitaToastType.error,
                                    );
                                  }
                                  return;
                                }
                              }

                              if (!context.mounted) return;
                              ref.read(preferencesProvider.notifier).updatePreference(biometricLogin: val);
                              context.read<PreferencesBloc>().add(UpdatePreferences(biometricLogin: val));
                            }
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      _buildSectionTitle(context, textTheme, 'Legal & Compliance'),
                      const SizedBox(height: 12),
                      _buildSettingsCard(
                        context,
                        children: [
                          _buildActionRow(context, textTheme, Icons.privacy_tip_rounded, l10n.privacyPolicy, '', true, () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const PrivacyPolicyScreen()),
                            );
                          }),
                          _buildActionRow(context, textTheme, Icons.delete_forever_rounded, l10n.deleteAccount, '', false, () {
                            _showDeleteAccountDialog(context);
                          }, textColor: AsmitaPalette.actionRed, iconColor: AsmitaPalette.actionRed),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            );
          },
                loading: () => _buildSettingsSkeleton(context),
                error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.red))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, TextTheme textTheme, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: textTheme.bodySmall?.copyWith(
          color: Theme.of(context).textTheme.bodySmall?.color,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(BuildContext context, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildToggleRow(
    BuildContext context,
    TextTheme textTheme,
    IconData icon,
    String title,
    bool value,
    bool showBorder,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: showBorder ? Border(bottom: BorderSide(color: Theme.of(context).dividerColor, width: 1)) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Center(
              child: Icon(icon, color: Theme.of(context).iconTheme.color, size: 22),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyLarge?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 32,
            child: Switch(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow(
    BuildContext context,
    TextTheme textTheme,
    IconData icon,
    String title,
    String trailingText,
    bool showBorder,
    VoidCallback onTap, {
    Color? textColor,
    Color? iconColor,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: showBorder ? Border(bottom: BorderSide(color: Theme.of(context).dividerColor, width: 1)) : null,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Center(
                  child: Icon(icon, color: iconColor ?? Theme.of(context).iconTheme.color, size: 22),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyLarge?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              if (trailingText.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  trailingText,
                  style: textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              SizedBox(
                width: 20,
                height: 20,
                child: Center(
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: iconColor ?? Theme.of(context).iconTheme.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    bool isLoading = false;
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AsmitaDialog(
            title: 'Delete Account',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Are you sure you want to delete your account? This action cannot be undone and will permanently remove your data.',
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: isLoading ? null : () => Navigator.pop(context),
                      child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: isLoading ? null : () async {
                        setState(() => isLoading = true);
                        try {
                          await di.sl<AuthRepository>().deleteAccount();
                          if (context.mounted) {
                            Navigator.pop(context); // close dialog
                            AsmitaToast.show(context, message: 'Account deleted successfully', type: AsmitaToastType.success);
                            context.read<AuthBloc>().add(AuthLogoutRequested());
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AsmitaToast.show(context, message: 'Could not delete account. Please try again.', type: AsmitaToastType.error);
                          }
                        } finally {
                          if (context.mounted) {
                            setState(() => isLoading = false);
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary),
                      child: isLoading 
                        ? const SizedBox(
                            width: 18, 
                            height: 18, 
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.surface)),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
      ),
    );
  }

  void _showApprovalSoundPicker(BuildContext context, WidgetRef ref, String currentSound) {
    final sounds = [
      {
        'key': 'asmita_alert_1',
        'label': 'AsmitA Alert 1 (Default)',
        'asset': 'assets/audio/notifications/approvals/AsmitA Alert 1.wav'
      },
      {
        'key': 'asmita_alert_2',
        'label': 'AsmitA Alert 2',
        'asset': 'assets/audio/notifications/approvals/AsmitA Alert 2.wav'
      },
    ];
    final player = AudioPlayer();

    showCupertinoModalPopup(
      context: context,
      builder: (modalContext) => SafeArea(
        child: CupertinoActionSheet(
          title: const Text('Select Approval Alert Sound'),
          message: const Text('Plays when visitors request entry at the gate'),
          actions: sounds.map((s) {
            final key = s['key']!;
            final label = s['label']!;
            final asset = s['asset']!;
            final isSelected = key == currentSound;
            return CupertinoActionSheetAction(
              onPressed: () async {
                try {
                  await player.setAsset(asset);
                  await player.play();
                } catch (_) {}
                if (key != currentSound) {
                  ref.read(preferencesProvider.notifier).updatePreference(approvalSound: key);
                  if (context.mounted) {
                    AsmitaToast.show(context, message: 'Approval sound: $label', type: AsmitaToastType.success);
                  }
                }
                if (modalContext.mounted) {
                  Navigator.pop(modalContext);
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSelected)
                    Icon(Icons.check_circle_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
                  if (isSelected) const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).textTheme.bodyLarge?.color,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {
              player.dispose();
              Navigator.pop(modalContext);
            },
            isDestructiveAction: true,
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
  }

  void _showNotificationSoundPicker(BuildContext context, WidgetRef ref, String currentSound) {
    final sounds = [
      {
        'key': 'asmita_notification_1',
        'label': 'AsmitA Notification 1 (Default)',
        'asset': 'assets/audio/notifications/campaigns/AsmitA Notifications 1.wav'
      },
      {
        'key': 'asmita_notification_2',
        'label': 'AsmitA Notification 2',
        'asset': 'assets/audio/notifications/campaigns/AsmitA Notifications 2.wav'
      },
    ];
    final player = AudioPlayer();

    showCupertinoModalPopup(
      context: context,
      builder: (modalContext) => SafeArea(
        child: CupertinoActionSheet(
          title: const Text('Select Notification Sound'),
          message: const Text('Plays for society announcements and general updates'),
          actions: sounds.map((s) {
            final key = s['key']!;
            final label = s['label']!;
            final asset = s['asset']!;
            final isSelected = key == currentSound;
            return CupertinoActionSheetAction(
              onPressed: () async {
                try {
                  await player.setAsset(asset);
                  await player.play();
                } catch (_) {}
                if (key != currentSound) {
                  ref.read(preferencesProvider.notifier).updatePreference(notificationSound: key);
                  if (context.mounted) {
                    AsmitaToast.show(context, message: 'Notification sound: $label', type: AsmitaToastType.success);
                  }
                }
                if (modalContext.mounted) {
                  Navigator.pop(modalContext);
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSelected)
                    Icon(Icons.check_circle_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
                  if (isSelected) const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).textTheme.bodyLarge?.color,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () {
              player.dispose();
              Navigator.pop(modalContext);
            },
            isDestructiveAction: true,
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
  }

  void _showLanguagePicker(BuildContext context, WidgetRef ref, String currentLanguage) {
    final l10n = AppLocalizations.of(context)!;
    final languages = [
      {'name': 'English', 'localName': l10n.english}, 
      {'name': 'Hindi', 'localName': l10n.hindi}, 
      {'name': 'Marathi', 'localName': l10n.marathi}, 
      {'name': 'Urdu', 'localName': l10n.urdu}, 
      {'name': 'Arabic', 'localName': l10n.arabic}
    ];
    
    showCupertinoModalPopup(
      context: context,
      builder: (context) => SafeArea(
        child: CupertinoActionSheet(
          title: Text(l10n.selectLanguage),
          actions: languages.map((langMap) {
            final lang = langMap['name']!;
            final localName = langMap['localName']!;
            return CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                if (lang != currentLanguage) {
                  ref.read(preferencesProvider.notifier).updatePreference(language: lang);
                  try { context.read<PreferencesBloc>().add(UpdatePreferences(language: lang)); } catch (_) {}
                }
              },
              child: Text(
                localName,
                style: TextStyle(
                  color: lang == currentLanguage ? Theme.of(context).colorScheme.primary : Theme.of(context).textTheme.bodyLarge?.color,
                  fontWeight: lang == currentLanguage ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            );
          }).toList(),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            isDestructiveAction: true,
            child: Text(l10n.cancel),
          ),
        ),
      ),
    );
  }

  void _showThemePicker(BuildContext context, WidgetRef ref, String currentTheme) {
    final themes = ['System', 'Light', 'Dark'];
    showCupertinoModalPopup(
      context: context,
      builder: (context) => SafeArea(
        child: CupertinoActionSheet(
          title: const Text('Select App Theme'),
          actions: themes.map((theme) {
            return CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                if (theme != currentTheme) {
                  ref.read(preferencesProvider.notifier).updatePreference(appTheme: theme);
                  try { context.read<PreferencesBloc>().add(UpdatePreferences(appTheme: theme)); } catch (_) {}
                  AsmitaToast.show(context, message: 'Theme changed to $theme', type: AsmitaToastType.success);
                }
              },
              child: Text(
                theme,
                style: TextStyle(
                  color: theme == currentTheme ? Theme.of(context).colorScheme.primary : Theme.of(context).textTheme.bodyLarge?.color,
                  fontWeight: theme == currentTheme ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            );
          }).toList(),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            isDestructiveAction: true,
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final fieldFill = isDark ? AsmitaPalette.surfaceDark : Colors.white;
          final fieldText = isDark ? Colors.white : AsmitaPalette.textDark;
          final hintColor = isDark
              ? AsmitaPalette.textDarkModeMuted
              : AsmitaPalette.textLight;
          InputDecoration passwordDecoration(String hint) => InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: hintColor, fontSize: 14),
                filled: true,
                fillColor: fieldFill,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: Theme.of(context).dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: Theme.of(context).dividerColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 1.5,
                  ),
                ),
              );

          return AsmitaDialog(
            title: 'Change Password',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPasswordController,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: fieldText, fontSize: 14),
                  decoration: passwordDecoration('Current Password'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPasswordController,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: fieldText, fontSize: 14),
                  decoration: passwordDecoration('New Password'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  style: TextStyle(color: fieldText, fontSize: 14),
                  decoration: passwordDecoration('Confirm New Password'),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: isLoading ? null : () => Navigator.pop(context),
                      child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: isLoading ? null : () async {
                        final current = currentPasswordController.text;
                        final newPass = newPasswordController.text;
                        final confirm = confirmPasswordController.text;
                        
                        if (current.isEmpty || newPass.isEmpty) {
                          AsmitaToast.show(context, message: 'Please fill all fields', type: AsmitaToastType.error);
                          return;
                        }
                        if (newPass != confirm) {
                          AsmitaToast.show(context, message: 'New passwords do not match', type: AsmitaToastType.error);
                          return;
                        }
                        
                        setState(() => isLoading = true);
                        try {
                          await di.sl<AuthRepository>().changePassword(current, newPass);
                          if (context.mounted) {
                            Navigator.pop(context);
                            AsmitaToast.show(context, message: 'Password changed successfully', type: AsmitaToastType.success);
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AsmitaToast.show(context, message: 'Could not change password. Please check your current password.', type: AsmitaToastType.error);
                          }
                        } finally {
                          if (context.mounted) {
                            setState(() => isLoading = false);
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary),
                      child: isLoading 
                        ? const SizedBox(
                            width: 18, 
                            height: 18, 
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text('Save', style: TextStyle(color: Theme.of(context).colorScheme.surface)),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _buildSettingsSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section 1: Notifications & Alerts (5 rows: 2 toggles + 3 action rows)
            _buildSectionTitle(context, Theme.of(context).textTheme, 'Notifications & Alerts'),
            const SizedBox(height: 12),
            _buildSettingsSkeletonCard(
              context,
              isDark: isDark,
              rows: [
                _buildToggleSkeletonRow(context, width: 140, showBorder: true),
                _buildToggleSkeletonRow(context, width: 110, showBorder: true),
                _buildActionSkeletonRow(context, titleWidth: 160, trailingWidth: 60, showBorder: true),
                _buildActionSkeletonRow(context, titleWidth: 140, trailingWidth: 50, showBorder: true),
                _buildActionSkeletonRow(context, titleWidth: 130, trailingWidth: 50, showBorder: false),
              ],
            ),
            const SizedBox(height: 24),

            // Section 2: Preferences (2 action rows)
            _buildSectionTitle(context, Theme.of(context).textTheme, 'Preferences'),
            const SizedBox(height: 12),
            _buildSettingsSkeletonCard(
              context,
              isDark: isDark,
              rows: [
                _buildActionSkeletonRow(context, titleWidth: 100, trailingWidth: 55, showBorder: true),
                _buildActionSkeletonRow(context, titleWidth: 90, trailingWidth: 45, showBorder: false),
              ],
            ),
            const SizedBox(height: 24),

            // Section 3: Security (1 action row + 1 toggle)
            _buildSectionTitle(context, Theme.of(context).textTheme, 'Security'),
            const SizedBox(height: 12),
            _buildSettingsSkeletonCard(
              context,
              isDark: isDark,
              rows: [
                _buildActionSkeletonRow(context, titleWidth: 130, trailingWidth: 0, showBorder: true),
                _buildToggleSkeletonRow(context, width: 120, showBorder: false),
              ],
            ),
            const SizedBox(height: 24),

            // Section 4: Legal & Compliance (2 action rows)
            _buildSectionTitle(context, Theme.of(context).textTheme, 'Legal & Compliance'),
            const SizedBox(height: 12),
            _buildSettingsSkeletonCard(
              context,
              isDark: isDark,
              rows: [
                _buildActionSkeletonRow(context, titleWidth: 120, trailingWidth: 0, showBorder: true),
                _buildActionSkeletonRow(context, titleWidth: 110, trailingWidth: 0, showBorder: false),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsSkeletonCard(
    BuildContext context, {
    required bool isDark,
    required List<Widget> rows,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).dividerColor,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: rows),
    );
  }

  Widget _buildToggleSkeletonRow(
    BuildContext context, {
    required double width,
    required bool showBorder,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: showBorder
            ? Border(bottom: BorderSide(color: Theme.of(context).dividerColor, width: 1))
            : null,
      ),
      child: Row(
        children: [
          AsmitaSkeleton.circle(size: 24),
          const SizedBox(width: 14),
          AsmitaSkeleton.text(width: width, height: 14, borderRadius: 4),
          const Spacer(),
          AsmitaSkeleton.pill(width: 44, height: 26),
        ],
      ),
    );
  }

  Widget _buildActionSkeletonRow(
    BuildContext context, {
    required double titleWidth,
    required double trailingWidth,
    required bool showBorder,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: showBorder
            ? Border(bottom: BorderSide(color: Theme.of(context).dividerColor, width: 1))
            : null,
      ),
      child: Row(
        children: [
          AsmitaSkeleton.circle(size: 24),
          const SizedBox(width: 14),
          AsmitaSkeleton.text(width: titleWidth, height: 14, borderRadius: 4),
          const Spacer(),
          if (trailingWidth > 0) ...[
            AsmitaSkeleton.text(width: trailingWidth, height: 12, borderRadius: 3),
            const SizedBox(width: 8),
          ],
          AsmitaSkeleton.bone(width: 14, height: 14, borderRadius: 3),
        ],
      ),
    );
  }
}
