
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/family_member.dart';
import '../../repositories/family_repository.dart';

class FamilyMembersScreen extends StatefulWidget {
  const FamilyMembersScreen({super.key});

  @override
  State<FamilyMembersScreen> createState() => _FamilyMembersScreenState();
}

class _FamilyMembersScreenState extends State<FamilyMembersScreen> {
  final FamilyRepository _repository = FamilyRepository.instance;

  bool _loading = true;
  bool _busy = false;
  String? _error;

  List<FamilyMember> get _members => _repository.members;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _repository.loadMembers(forceRefresh: forceRefresh);

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = _friendlyError(error);
      });
    }
  }

  String _friendlyError(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Firebase permission denied while saving or loading family '
              'members. Check the Firestore rules for users/{uid}/familyMembers '
              'and users/{uid}/nomineeSlots.';
        case 'failed-precondition':
          return 'Firestore setup requirement: ${error.message ?? 'an index or database configuration is missing.'}';
        case 'unavailable':
        case 'deadline-exceeded':
          return 'Firebase is temporarily unavailable. Check your internet '
              'connection and try again.';
        case 'unauthenticated':
          return 'Your sign-in session has expired. Please sign in again.';
        default:
          return 'Firebase error (${error.code}): '
              '${error.message ?? 'Please try again.'}';
      }
    }

    final rawMessage = error.toString().replaceFirst('Bad state: ', '');
    final message = rawMessage.toLowerCase();

    if (message.contains('own email address')) {
      return 'This is your own email address. '
          'Please enter another person’s email address.';
    }

    if (message.contains('own mobile number')) {
      return 'This is your own mobile number. '
          'Please enter the nominee’s mobile number.';
    }

    if (message.contains('more than two nominees') ||
        message.contains('already have two nominees') ||
        message.contains('maximum of 2 nominees')) {
      return 'You can add up to two nominees. '
          'Please remove an existing nominee before adding another.';
    }

    if (message.contains('verify your email')) {
      return 'Please verify your email address before continuing.';
    }

    if (message.contains('sign in')) {
      return 'Your session may have expired. Please sign in again.';
    }

    if (message.contains('mobile number to your profile')) {
      return 'Please add your mobile number to your profile before '
          'registering a nominee.';
    }

    if (error is StateError || error is ArgumentError) {
      return rawMessage;
    }

    return 'Something went wrong: $rawMessage';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddMember() async {
    final member = await showModalBottomSheet<FamilyMember>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFamilyMemberSheet(
        currentNomineeCount: _repository.nomineeCount,
      ),
    );

    if (member == null || !mounted) return;

    setState(() => _busy = true);

    try {
      await _repository.addMember(member);

      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Family member added successfully.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(_friendlyError(error));
    }
  }

  Future<void> _openEditMember(FamilyMember existingMember) async {
    final member = await showModalBottomSheet<FamilyMember>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFamilyMemberSheet(
        currentNomineeCount:
            _repository.nomineeCount - (existingMember.nominee ? 1 : 0),
        existingMember: existingMember,
      ),
    );

    if (member == null || !mounted) return;

    setState(() => _busy = true);

    try {
      await _repository.updateMember(member);

      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Family member updated successfully.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(_friendlyError(error));
    }
  }

  Future<void> _removeMember(FamilyMember member) async {
    final colors = Theme.of(context).colorScheme;

    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove family member?'),
        content: Text(
          'Are you sure you want to remove ${member.name} from your family list?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (shouldRemove != true || !mounted) return;

    setState(() => _busy = true);

    try {
      await _repository.removeMember(member.id);

      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Family member removed.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(_friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Family Members',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh family members',
            onPressed: _loading || _busy
                ? null
                : () => _loadMembers(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading || _busy ? null : _openAddMember,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Member'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorState()
              : Stack(
                  children: [
                    _members.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                            onRefresh: () =>
                                _loadMembers(forceRefresh: true),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                10,
                                16,
                                100,
                              ),
                              children: [
                                _buildHeader(),
                                const SizedBox(height: 14),
                                _nomineeCountCard(),
                                const SizedBox(height: 18),
                                ..._members.map(_buildMemberCard),
                              ],
                            ),
                          ),
                    if (_busy)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
    );
  }

  Widget _buildErrorState() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 60,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'We couldn’t load your family members',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _loadMembers(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            Icons.family_restroom_rounded,
            size: 30,
            color: colors.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Family',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Keep important family contact information organized in one place.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.4,
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nomineeCountCard() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = _repository.nomineeCount;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.verified_user_outlined,
            color: colors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nominees selected: $count of 2',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            count == 2 ? 'Limit reached' : '${2 - count} slot(s) available',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberCard(FamilyMember member) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: colors.primaryContainer,
                child: Text(
                  member.name.isEmpty ? '?' : member.name[0].toUpperCase(),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      member.relation.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                enabled: !_busy,
                onSelected: (value) {
                  if (value == 'edit') {
                    _openEditMember(member);
                  } else if (value == 'remove') {
                    _removeMember(member);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'remove', child: Text('Remove')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _detailRow(Icons.phone_outlined, member.phone),
          if (member.email.isNotEmpty) ...[
            const SizedBox(height: 8),
            _detailRow(Icons.email_outlined, member.email),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              if (member.nominee)
                _tag('Nominee', Icons.assignment_ind_outlined),
              if (member.beneficiary)
                _tag('Beneficiary', Icons.account_balance_outlined),
              if (member.emergencyContact)
                _tag('Emergency', Icons.emergency_outlined),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String value) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                ),
          ),
        ),
      ],
    );
  }

  Widget _tag(String text, IconData icon) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: colors.onSecondaryContainer,
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(30),
      children: [
        _buildHeader(),
        const SizedBox(height: 70),
        Icon(
          Icons.people_outline_rounded,
          size: 70,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(height: 18),
        Text(
          'No family members yet',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Add family members and choose up to two nominees.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _AddFamilyMemberSheet extends StatefulWidget {
  final int currentNomineeCount;
  final FamilyMember? existingMember;

  const _AddFamilyMemberSheet({
    required this.currentNomineeCount,
    this.existingMember,
  });

  @override
  State<_AddFamilyMemberSheet> createState() =>
      _AddFamilyMemberSheetState();
}

class _AddFamilyMemberSheetState extends State<_AddFamilyMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  FamilyRelation _relation = FamilyRelation.spouse;
  bool _nominee = false;
  bool _beneficiary = false;
  bool _emergencyContact = false;

  bool get _isEditing => widget.existingMember != null;

  bool get _canSelectNominee => widget.currentNomineeCount < 2;

  @override
  void initState() {
    super.initState();

    final member = widget.existingMember;
    if (member != null) {
      _nameController.text = member.name;
      _phoneController.text = member.phone;
      _emailController.text = member.email;
      _relation = member.relation;
      _nominee = member.nominee;
      _beneficiary = member.beneficiary;
      _emergencyContact = member.emergencyContact;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (_nominee && !_canSelectNominee) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You can add up to two nominees. '
            'Remove an existing nominee before adding another.',
          ),
        ),
      );
      return;
    }

    Navigator.pop(
      context,
      FamilyMember(
        id: widget.existingMember?.id ?? '',
        name: _nameController.text.trim(),
        relation: _relation,
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim().toLowerCase(),
        nominee: _nominee,
        beneficiary: _beneficiary,
        emergencyContact: _emergencyContact,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.88,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(26),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.outlineVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  _isEditing ? 'Edit Family Member' : 'Add Family Member',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isEditing
                      ? 'Update this family member’s information.'
                      : 'You can designate up to two nominees for your vault.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter the family member’s name.';
                    }

                    if (value.trim().length > 100) {
                      return 'Please use a name with 100 characters or fewer.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<FamilyRelation>(
                  initialValue: _relation,
                  decoration: const InputDecoration(
                    labelText: 'Relationship',
                    prefixIcon: Icon(Icons.family_restroom_outlined),
                  ),
                  items: FamilyRelation.values
                      .map(
                        (relation) => DropdownMenuItem(
                          value: relation,
                          child: Text(relation.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _relation = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.number,
                  maxLength: 10,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    hintText: 'Enter exactly 10 digits',
                    prefixIcon: Icon(Icons.phone_outlined),
                    counterText: '',
                  ),
                  validator: (value) {
                    final phone = value?.trim() ?? '';

                    if (phone.isEmpty) {
                      return 'Mobile number is required.';
                    }

                    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
                      return 'Mobile number must contain exactly 10 digits.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (required for nominees)',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';

                    if (_nominee && email.isEmpty) {
                      return 'Please enter the nominee’s email address.';
                    }

                    if (email.isNotEmpty &&
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                      return 'Please enter a valid email address.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 22),
                Text(
                  'Family Information',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _nominee,
                  onChanged: _canSelectNominee || _nominee
                      ? (value) => setState(
                            () => _nominee = value ?? false,
                          )
                      : null,
                  title: const Text('Nominee'),
                  subtitle: Text(
                    _canSelectNominee
                        ? 'May submit a death-verification request later.'
                        : 'You have already selected two nominees.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _beneficiary,
                  onChanged: (value) =>
                      setState(() => _beneficiary = value ?? false),
                  title: const Text('Beneficiary'),
                  subtitle: Text(
                    'Record this person as a beneficiary.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _emergencyContact,
                  onChanged: (value) => setState(
                    () => _emergencyContact = value ?? false,
                  ),
                  title: const Text('Emergency Contact'),
                  subtitle: Text(
                    'A person to contact in an emergency.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        _isEditing ? 'Save Changes' : 'Save Family Member',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
