
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSendingEmailVerification = false;
  bool _isRefreshingEmail = false;

  String? _loadError;
  DateTime? _createdAt;

  User? get _user => FirebaseAuth.instance.currentUser;

  DocumentReference<Map<String, dynamic>>? get _profileReference {
    final user = _user;

    if (user == null) return null;

    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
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

      final createdAt = data?['createdAt'];

      _createdAt = createdAt is Timestamp ? createdAt.toDate() : null;

      // Synchronize Firestore only with the currently verified
      // Firebase Authentication email.
      final currentEmail = refreshedUser.email;

      if (currentEmail != null &&
          data?['email'] != currentEmail) {
        await reference.set(
          {'email': currentEmail},
          SetOptions(merge: true),
        );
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

      String message;

      if (e.code == 'permission-denied') {
        message =
            'We couldn’t access your profile right now. Please try again.';
      } else if (e.code == 'unavailable' ||
          e.code == 'network-request-failed') {
        message =
            'We couldn’t load your profile. Check your connection and try again.';
      } else {
        message = 'We couldn’t load your profile. Please try again.';
      }

      setState(() {
        _loadError = message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loadError =
            'Something went wrong while loading your profile. Please try again.';
        _isLoading = false;
      });
    }
  }

  // SAVE NAME AND PHONE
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

    setState(() => _isSaving = true);

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();

      final existing = await reference.get();

      if (existing.exists) {
        await reference.update({
          'name': name,
          'phone': phone,
        });
      } else {
        await reference.set({
          'uid': user.uid,
          'name': name,
          'email': user.email ?? '',
          'phone': phone,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await user.updateDisplayName(name);

      if (!mounted) return;

      _showMessage('Your profile has been saved.');

      setState(() {
        _createdAt ??= DateTime.now();
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'user-token-expired' ||
          e.code == 'user-not-found') {
        _showMessage(
          'Your session may have expired. Please sign in again.',
        );
      } else {
        _showMessage(
          'Your profile details were saved, but we couldn’t update your account display name.',
        );
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;

      String message;

      if (e.code == 'permission-denied') {
        message = 'We couldn’t save your changes. Please try again.';
      } else if (e.code == 'unavailable' ||
          e.code == 'network-request-failed') {
        message =
            'We couldn’t save your changes. Check your connection and try again.';
      } else {
        message =
            'Something went wrong while saving your profile. Please try again.';
      }

      _showMessage(message);
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Something went wrong while saving your profile. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // SEND EMAIL CHANGE VERIFICATION
  Future<void> _sendEmailChangeVerification() async {
    if (_isSendingEmailVerification) return;

    final user = _user;
    final newEmail = _emailController.text.trim();

    if (user == null) {
      _showMessage('Please sign in again.');
      return;
    }

    if (newEmail.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(newEmail)) {
      _showMessage('Please enter a valid email address.');
      return;
    }

    if (newEmail.toLowerCase() == user.email?.toLowerCase()) {
      _showMessage(
        'This is already your current email address.',
      );
      return;
    }

    setState(() {
      _isSendingEmailVerification = true;
    });

    try {
      await user.verifyBeforeUpdateEmail(newEmail);

      if (!mounted) return;

      _showMessage(
        'Verification email sent to $newEmail. '
        'Open the link to complete the email change.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case 'email-already-in-use':
          _showMessage('This email address is already in use.');
          break;

        case 'invalid-email':
          _showMessage('Please enter a valid email address.');
          break;

        case 'requires-recent-login':
          _showMessage(
            'For security, please sign out and sign in again before changing your email.',
          );
          break;

        case 'network-request-failed':
          _showMessage(
            'Network error. Check your internet connection.',
          );
          break;

        default:
          _showMessage(
            e.message ??
                'Unable to send verification email. Please try again.',
          );
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Something went wrong while sending the verification email.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSendingEmailVerification = false;
        });
      }
    }
  }

  // REFRESH EMAIL AFTER VERIFICATION
  Future<void> _refreshEmailStatus() async {
    if (_isRefreshingEmail) return;

    final user = _user;
    final reference = _profileReference;

    if (user == null || reference == null) {
      _showMessage('Please sign in again.');
      return;
    }

    setState(() {
      _isRefreshingEmail = true;
    });

    try {
      await user.reload();

      final refreshedUser = FirebaseAuth.instance.currentUser;

      if (refreshedUser == null) {
        if (!mounted) return;

        _showMessage('Please sign in again.');
        return;
      }

      final updatedEmail = refreshedUser.email;

      if (updatedEmail == null || updatedEmail.isEmpty) {
        if (!mounted) return;

        _showMessage('Unable to retrieve your current email.');
        return;
      }

      // Save the verified Firebase email to Firestore.
      await reference.set(
        {'email': updatedEmail},
        SetOptions(merge: true),
      );

      if (!mounted) return;

      setState(() {
        _emailController.text = updatedEmail;
      });

      _showMessage(
        'Your email address has been refreshed successfully.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.message ?? 'Unable to refresh your email. Please try again.',
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.code == 'permission-denied'
            ? 'Email verified, but Firestore could not be updated. Check your database rules.'
            : 'Email verified, but your profile could not be synchronized.',
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Something went wrong while refreshing your email.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingEmail = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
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
            onPressed: _isLoading || _isSaving ? null : _loadProfile,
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

    final initial = displayName.isNotEmpty
        ? displayName[0].toUpperCase()
        : 'U';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 46,
                  backgroundColor:
                      theme.colorScheme.primaryContainer,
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
                  enabled: !_isSaving,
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
                  enabled: !_isSaving,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                    hintText: 'Enter your mobile number',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final digits =
                        (value ?? '').replaceAll(RegExp(r'\D'), '');

                    if (digits.length < 10 || digits.length > 15) {
                      return 'Please enter a valid mobile number.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 28),

                // EMAIL CHANGE SECTION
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
                  enabled: !_isSaving &&
                      !_isSendingEmailVerification &&
                      !_isRefreshingEmail,
                  decoration: const InputDecoration(
                    labelText: 'New Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    hintText: 'Enter your new email',
                    helperText:
                        'Your login email changes after verification.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final enteredEmail = (value ?? '').trim();

                    if (enteredEmail.isEmpty) {
                      return 'Please enter an email address.';
                    }

                    if (!RegExp(
                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                    ).hasMatch(enteredEmail)) {
                      return 'Please enter a valid email address.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isSendingEmailVerification ||
                            _isRefreshingEmail
                        ? null
                        : () {
                            if (_emailController.text.trim().isEmpty ||
                                !RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(
                                  _emailController.text.trim(),
                                )) {
                              _showMessage(
                                'Please enter a valid email address.',
                              );
                              return;
                            }

                            _sendEmailChangeVerification();
                          },
                    icon: _isSendingEmailVerification
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(
                            Icons.mark_email_read_outlined,
                          ),
                    label: Text(
                      _isSendingEmailVerification
                          ? 'Sending verification...'
                          : 'Send Verification Email',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed:
                        _isRefreshingEmail ||
                                _isSendingEmailVerification
                            ? null
                            : _refreshEmailStatus,
                    icon: _isRefreshingEmail
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _isRefreshingEmail
                          ? 'Refreshing email...'
                          : 'I have verified my new email',
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _saveProfile,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving ? 'Saving...' : 'Save Changes',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ACCOUNT INFORMATION',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),

                  _infoRow('Authentication', 'Firebase Auth'),

                  const SizedBox(height: 10),

                  _infoRow(
                    'Account created',
                    _createdAt == null
                        ? 'Not available'
                        : _formatDate(_createdAt!),
                  ),

                  const SizedBox(height: 10),

                  _infoRow(
                    'User ID',
                    user?.uid ?? 'Not available',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Your User ID identifies your account in Firebase. '
            'Do not share it publicly.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(value),
        ),
      ],
    );
  }
}
