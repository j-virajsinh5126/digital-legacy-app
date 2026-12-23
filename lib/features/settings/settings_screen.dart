
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme_controller.dart';
import '../../services/account_deletion_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isSigningOut = false;
  bool _isSendingResetEmail = false;
  bool _isDeletingAccount = false;
  bool _isAdmin = false;
  bool _checkingRole = true;

  User? get _user => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _checkAdminRole();
  }

  Future<void> _checkAdminRole() async {
    try {
      final user = _user;

      if (user == null) return;

      final tokenResult = await user.getIdTokenResult(true);
      final isAdmin = tokenResult.claims?['admin'] == true;

      if (mounted) {
        setState(() {
          _isAdmin = isAdmin;
        });
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Unable to verify account permissions.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _checkingRole = false;
        });
      }
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _user?.email;

    if (email == null || email.isEmpty) {
      _showMessage('No email address is associated with this account.');
      return;
    }

    setState(() => _isSendingResetEmail = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      if (!mounted) return;

      _showMessage('Password reset email request sent.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.code == 'network-request-failed'
            ? 'Network error. Check your internet connection.'
            : 'Unable to request a password reset. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSendingResetEmail = false);
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 32),
        title: const Text('Sign out?'),
        content: const Text(
          'You will need to log in again to access your Family Vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _signOut();
  }

  Future<void> _signOut() async {
    setState(() => _isSigningOut = true);

    try {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      context.go('/login');
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not sign out. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  Future<void> _showThemeSelector() async {
    final controller = ThemeController.instance;

    final selectedTheme = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose appearance',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                _ThemeOption(
                  title: 'Light mode',
                  subtitle: 'Use the light appearance',
                  icon: Icons.light_mode_outlined,
                  selected: controller.themeMode == ThemeMode.light,
                  onTap: () => Navigator.pop(sheetContext, ThemeMode.light),
                ),
                _ThemeOption(
                  title: 'Dark mode',
                  subtitle: 'Use the dark appearance',
                  icon: Icons.dark_mode_outlined,
                  selected: controller.themeMode == ThemeMode.dark,
                  onTap: () => Navigator.pop(sheetContext, ThemeMode.dark),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedTheme != null) {
      await controller.setTheme(selectedTheme);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    if (_isAdmin) {
      _showMessage('Admin accounts cannot be deleted here.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.warning_amber_rounded,
          size: 36,
          color: Theme.of(dialogContext).colorScheme.error,
        ),
        title: const Text('Delete account permanently?'),
        content: const SingleChildScrollView(
          child: Text(
            'This action cannot be undone.\n\n'
            'Your account and its associated personal data will be '
            'permanently deleted. If you are a nominee, your deletion '
            'must not delete the Primary Member’s vault.\n\n'
            'You will lose access to Digital Legacy.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _reauthenticateAndDelete();
  }

  Future<void> _reauthenticateAndDelete() async {
    final user = _user;

    if (user == null) {
      _showMessage('Please sign in again.');
      return;
    }

    if (user.email == null) {
      _showMessage(
        'Password confirmation is unavailable for this sign-in method.',
      );
      return;
    }

    final passwordController = TextEditingController();

    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        bool obscure = true;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Confirm your identity'),
              content: TextField(
                controller: passwordController,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Current password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () {
                      setDialogState(() => obscure = !obscure);
                    },
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final value = passwordController.text.trim();

                    if (value.isEmpty) return;

                    Navigator.pop(dialogContext, value);
                  },
                  child: const Text('Confirm'),
                ),
              ],
            );
          },
        );
      },
    );

    passwordController.dispose();

    if (password == null || password.isEmpty || !mounted) return;

    await _deleteAccount(password);
  }

  Future<void> _deleteAccount(String password) async {
    final user = _user;

    if (user == null || user.email == null) return;

    setState(() => _isDeletingAccount = true);

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      // The backend determines the authenticated UID from the token.
      await AccountDeletionService().deleteCurrentAccount();

      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      context.go('/login');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        _showMessage('Incorrect password. Please try again.');
      } else if (e.code == 'network-request-failed') {
        _showMessage('Network error. Check your internet connection.');
      } else {
        _showMessage(
          e.message ?? 'Unable to delete account.',
        );
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingAccount = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = _user;
    final controller = ThemeController.instance;

    final displayName = user?.displayName?.trim();
    final name = displayName == null || displayName.isEmpty
        ? 'Digital Legacy User'
        : displayName;

    final email = user?.email ?? 'No email available';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildProfileCard(name, email),

          const SizedBox(height: 28),

          _sectionTitle(context, 'ACCOUNT'),
          const SizedBox(height: 8),

          _SettingsTile(
            icon: Icons.person_outline_rounded,
            title: 'User Profile',
            subtitle: 'Edit your name and mobile number',
            onTap: () => context.push('/profile'),
          ),

          _SettingsTile(
            icon: Icons.email_outlined,
            title: 'Email Address',
            subtitle: email,
            onTap: () => _showMessage(
              'Your login email is managed by Firebase Authentication.',
            ),
          ),

          const SizedBox(height: 24),

          _sectionTitle(context, 'APPEARANCE'),
          const SizedBox(height: 8),

          AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              return _SettingsTile(
                icon: controller.isDarkMode
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                title: 'App Theme',
                subtitle: controller.isDarkMode
                    ? 'Dark mode'
                    : 'Light mode',
                onTap: _showThemeSelector,
              );
            },
          ),

          const SizedBox(height: 24),

          _sectionTitle(context, 'SECURITY'),
          const SizedBox(height: 8),

          _SettingsTile(
            icon: Icons.lock_reset_rounded,
            title: 'Reset Password',
            subtitle: 'Receive a password reset email',
            trailing: _isSendingResetEmail
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _isSendingResetEmail ? null : _sendPasswordReset,
          ),

          if (!_checkingRole && !_isAdmin) ...[
            const SizedBox(height: 24),

            _sectionTitle(context, 'DANGER ZONE'),
            const SizedBox(height: 8),

            Card(
              child: ListTile(
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: colors.error,
                ),
                title: Text(
                  'Delete Account',
                  style: TextStyle(
                    color: colors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Permanently delete your account and associated data',
                ),
                trailing: _isDeletingAccount
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        color: colors.error,
                      ),
                onTap: _isDeletingAccount
                    ? null
                    : _confirmDeleteAccount,
              ),
            ),
          ],

          const SizedBox(height: 24),

          OutlinedButton.icon(
            onPressed: _isSigningOut || _isDeletingAccount
                ? null
                : _confirmSignOut,
            icon: _isSigningOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded),
            label: Text(
              _isSigningOut ? 'Signing out...' : 'Sign Out',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              minimumSize: const Size(double.infinity, 54),
              side: BorderSide(color: colors.error),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),

          const SizedBox(height: 16),

          Center(
            child: Text(
              'Digital Legacy',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildProfileCard(String name, String email) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final initial = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : 'U';

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push('/profile'),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'YOUR ACCOUNT',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primaryContainer,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          email,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Personal account',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 17),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 13),
              Row(
                children: [
                  Icon(
                    Icons.manage_accounts_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'Manage your personal details',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: colors.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: colors.primary)
          : null,
      onTap: onTap,
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        leading: Icon(icon, color: colors.primary),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailing ??
            (onTap == null
                ? null
                : const Icon(Icons.chevron_right_rounded)),
      ),
    );
  }
}
