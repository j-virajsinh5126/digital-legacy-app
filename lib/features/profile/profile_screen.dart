import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isRefreshingEmail = false;

  String? _loadError;
  String? _pendingEmail;

  User? get _user => FirebaseAuth.instance.currentUser;

  DocumentReference<Map<String, dynamic>>? get _profileReference {
    final user = _user;
    if (user == null) return null;

    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProfile();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  // Refresh Firebase email when the user returns from the verification link.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _refreshEmailStatus(silent: true);
    }
  }

  // LOAD PROFILE
  Future<void> _loadProfile() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final user = _user;
      final reference = _profileReference;

      if (user == null || reference == null) {
        if (!mounted) return;

        setState(() {
          _loadError = 'Your session has ended. Please sign in again.';
          _isLoading = false;
        });
        return;
      }

      await user.reload();

      final refreshedUser = FirebaseAuth.instance.currentUser;

      if (refreshedUser == null) {
        if (!mounted) return;

        setState(() {
          _loadError = 'Your session has ended. Please sign in again.';
          _isLoading = false;
        });
        return;
      }

      final snapshot = await reference.get();
      final data = snapshot.data();

      if (!mounted) return;

      _nameController.text =
          (data?['name'] as String?) ?? refreshedUser.displayName ?? '';

      _phoneController.text = (data?['phone'] as String?) ?? '';

      _emailController.text = refreshedUser.email ?? '';

      // Keep Firestore synchronized with Firebase Authentication.
      final currentEmail = refreshedUser.email;

      if (currentEmail != null && data?['email'] != currentEmail) {
        await reference.set({'email': currentEmail}, SetOptions(merge: true));
      }

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = null;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _loadError = e.code == 'network-request-failed'
            ? 'Check your internet connection and try again.'
            : 'We couldn’t verify your session. Please sign in again.';
        _isLoading = false;
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;

      setState(() {
        _loadError = e.code == 'permission-denied'
            ? 'We couldn’t access your profile. Please try again.'
            : 'We couldn’t load your profile. Check your connection and try again.';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loadError = 'Something went wrong while loading your profile. Please try again.';
        _isLoading = false;
      });
    }
  }

  // SAVE PROFILE AND REQUEST EMAIL VERIFICATION
  Future<void> _saveProfile() async {
    if (_isSaving) return;

    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final user = _user;
    final reference = _profileReference;

    if (user == null || reference == null) {
      _showMessage('Your session has ended. Please sign in again.');
      return;
    }

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final newEmail = _emailController.text.trim();
    final currentEmail = user.email ?? '';

    final emailChanged = newEmail.toLowerCase() != currentEmail.toLowerCase();

    setState(() => _isSaving = true);

    try {
      // Save name and phone independently of email verification.
      await reference.set({
        'uid': user.uid,
        'name': name,
        'phone': phone,
        'email': currentEmail,
      }, SetOptions(merge: true));

      await user.updateDisplayName(name);

      if (emailChanged) {
        try {
          // Firebase sends a verification link to the NEW email.
          // The current email remains active until verification succeeds.
          await user.verifyBeforeUpdateEmail(newEmail);

          _pendingEmail = newEmail;

          if (!mounted) return;

          _showMessage(
            'Verification link sent to $newEmail. '
            'Open that email and click the verification link. '
            'Your current email remains active until verification succeeds.',
          );
        } on FirebaseAuthException catch (e) {
          if (!mounted) return;

          if (e.code == 'email-already-in-use') {
            _showMessage('This email address is already in use.');
          } else if (e.code == 'invalid-email') {
            _showMessage('Please enter a valid email address.');
          } else if (e.code == 'requires-recent-login') {
            _showMessage(
              'For security, Firebase requires you to authenticate again '
              'before changing your email. Your current email has not changed.',
            );
          } else if (e.code == 'network-request-failed') {
            _showMessage(
              'Network error. Your profile details were saved, '
              'but the verification email could not be sent.',
            );
          } else {
            _showMessage(
              e.message ??
                  'Unable to send the verification email. Please try again.',
            );
          }
        }
      } else {
        if (!mounted) return;
        _showMessage('Your profile has been saved successfully.');
      }

      if (!mounted) return;

      setState(() {});
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.message ?? 'Unable to update your account. Please try again.',
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.code == 'permission-denied'
            ? 'We couldn’t save your profile. Please check your access and try again.'
            : 'Unable to save your profile. Please try again.',
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // REFRESH EMAIL AFTER USER VERIFIES THE NEW ADDRESS.
  Future<void> _refreshEmailStatus({bool silent = false}) async {
    if (_isRefreshingEmail || _isSaving) return;

    final user = _user;
    final reference = _profileReference;

    if (user == null || reference == null) {
      if (!silent) {
        _showMessage('Please sign in again.');
      }
      return;
    }

    if (mounted) {
      setState(() => _isRefreshingEmail = true);
    }

    try {
      await user.reload();

      final refreshedUser = FirebaseAuth.instance.currentUser;
      final updatedEmail = refreshedUser?.email;

      if (refreshedUser == null ||
          updatedEmail == null ||
          updatedEmail.isEmpty) {
        if (!silent && mounted) {
          _showMessage('Unable to retrieve your current email.');
        }
        return;
      }

      final emailChanged =
          updatedEmail.toLowerCase() !=
          (_emailController.text.trim().toLowerCase());

      // Firebase Authentication is the source of truth.
      // Update Firestore only after Firebase confirms the email change.
      if (emailChanged) {
        await reference.set({'email': updatedEmail}, SetOptions(merge: true));

        if (!mounted) return;

        setState(() {
          _emailController.text = updatedEmail;
          _pendingEmail = null;
        });

        _showMessage(
          'Your new email address has been verified and updated successfully.',
        );
      } else {
        // No change means the new address may still be awaiting verification.
        // Do not replace the user's pending email entry with the old email.
        if (!silent && mounted) {
          _showMessage(
            'Your new email has not been verified yet. '
            'Please open the verification link sent to your new email.',
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      if (!silent && mounted) {
        _showMessage(
          e.message ?? 'Unable to refresh your email. Please try again.',
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showMessage(
          'Firebase Authentication was refreshed, but Firestore could not '
          'be synchronized. Please try refreshing again.',
        );
      }
    } catch (_) {
      if (!silent && mounted) {
        _showMessage('Unable to refresh your email. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshingEmail = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = _user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('User Profile'),
        actions: [
          IconButton(
            tooltip: 'Refresh profile',
            onPressed: _isLoading || _isSaving || _isRefreshingEmail
                ? null
                : _loadProfile,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? _buildErrorState()
          : _buildProfileForm(theme, user),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 52),
            const SizedBox(height: 16),
            Text(_loadError!, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileForm(ThemeData theme, User? user) {
    final email = user?.email ?? 'No email available';
    final displayName = _nameController.text.trim();

    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // PROFILE HEADER
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 46,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    initial,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  displayName.isEmpty ? 'Your Profile' : displayName,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          Text(
            'PERSONAL INFORMATION',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),

          const SizedBox(height: 14),

          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  enabled: !_isSaving && !_isRefreshingEmail,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your full name.';
                    }

                    if (value.trim().length < 2) {
                      return 'Your name must contain at least 2 characters.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 18),

                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  enabled: !_isSaving && !_isRefreshingEmail,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                    hintText: 'Enter your mobile number',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');

                    if (digits.length < 10 || digits.length > 15) {
                      return 'Please enter a valid mobile number.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 28),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'EMAIL ADDRESS',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: !_isSaving && !_isRefreshingEmail,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    helperText: 'A verification link will be sent when you change your email.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final enteredEmail = (value ?? '').trim();

                    if (enteredEmail.isEmpty) {
                      return 'Please enter an email address.';
                    }

                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(enteredEmail)) {
                      return 'Please enter a valid email address.';
                    }

                    return null;
                  },
                ),

                if (_pendingEmail != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Verification pending for $_pendingEmail. '
                      'Open the verification email, then return to the app.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _isRefreshingEmail
                        ? null
                        : () => _refreshEmailStatus(),
                    icon: _isRefreshingEmail
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _isRefreshingEmail
                          ? 'Checking verification...'
                          : 'Check verification status',
                    ),
                  ),
                ],

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSaving || _isRefreshingEmail
                        ? null
                        : _saveProfile,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                    ),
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
