import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';



class DashboardScreen extends StatelessWidget {

  const DashboardScreen({super.key});



  @override

  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: const Color(0xFFF5F7FF),

      appBar: AppBar(

        backgroundColor: const Color(0xFFF5F7FF),

        foregroundColor: const Color(0xFF0F172A),

        surfaceTintColor: Colors.transparent,

        elevation: 0,

        title: const Text(

          'Digital Legacy',

          style: TextStyle(fontWeight: FontWeight.w800),

        ),

        actions: [

          IconButton(

            tooltip: 'Notifications',

            onPressed: () => context.push('/notifications'),

            icon: const Icon(Icons.notifications_none_rounded),

          ),

          IconButton(

            tooltip: 'Profile',

            onPressed: () => context.push('/profile'),

            icon: const Icon(Icons.account_circle_outlined),

          ),

          const SizedBox(width: 6),

        ],

      ),

      body: SafeArea(

        child: SingleChildScrollView(

          padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [

              _buildWelcomeCard(),
              FutureBuilder<IdTokenResult>(
                future: FirebaseAuth.instance.currentUser?.getIdTokenResult(),
                builder: (context, snapshot) {
                  if (snapshot.data?.claims?['admin'] != true) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _buildAdminEntry(context),
                  );
                },
              ),
              const SizedBox(height: 22),



              const Text(

                'Family Overview',

                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),

              ),

              const SizedBox(height: 12),

              _buildOverviewGrid(),



              const SizedBox(height: 24),



              const Text(

                'Family',

                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),

              ),

              const SizedBox(height: 12),

              _buildFamilyCard(context),



              const SizedBox(height: 24),



              const Text(

                'Your Vault',

                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),

              ),

              const SizedBox(height: 12),

              _buildVaultGrid(context),



              // Separate death certificate submission section.*

              const SizedBox(height: 24),

              const Text(

                'Verification & Access',

                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),

              ),

              const SizedBox(height: 12),

              _buildDeathCertificateCard(context),



              const SizedBox(height: 24),

              _buildEmergencyCard(),

            ],

          ),

        ),

      ),

    );

  }



  Widget _buildAdminEntry(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/admin'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFD8E6FF)),
          ),
          child: const Row(
            children: [
              CircleAvatar(
                backgroundColor: Color(0xFFEBF4FF),
                child: Icon(Icons.admin_panel_settings_rounded, color: Color(0xFF0052CC)),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.w800)),
                    SizedBox(height: 3),
                    Text('Review death verification requests', style: TextStyle(fontSize: 12, color: Colors.black54)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Color(0xFF0052CC)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeCard() {

    return Container(

      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(

        gradient: const LinearGradient(

          colors: [Color(0xFF007AFF), Color(0xFF00C6FF)],

        ),

        borderRadius: BorderRadius.circular(28),

        boxShadow: [

          BoxShadow(

            color: Color(0x26007AFF),

            blurRadius: 24,

            offset: Offset(0, 12),

          ),

        ],

      ),

      child: const Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Icon(Icons.shield_rounded, color: Colors.white, size: 34),

          SizedBox(height: 16),

          Text(

            'Your family’s future, thoughtfully protected.',

            style: TextStyle(

              color: Colors.white,

              fontSize: 22,

              fontWeight: FontWeight.w800,

            ),

          ),

          SizedBox(height: 8),

          Text(

            "Keep your family's important information and documents "

            'organized in one secure place.',

            style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),

          ),

        ],

      ),

    );

  }



  Widget _buildOverviewGrid() {

    return GridView.count(

      crossAxisCount: 2,

      crossAxisSpacing: 12,

      mainAxisSpacing: 12,

      shrinkWrap: true,

      physics: const NeverScrollableScrollPhysics(),

      childAspectRatio: 1.45,

      children: const [

        _OverviewCard(

          icon: Icons.people_rounded,

          title: 'Family',

          value: 'Manage',

        ),

        _OverviewCard(

          icon: Icons.description_rounded,

          title: 'Documents',

          value: 'Secure Vault',

        ),

        _OverviewCard(

          icon: Icons.account_balance_rounded,

          title: 'Assets',

          value: 'Manage',

        ),

        _OverviewCard(

          icon: Icons.shield_rounded,

          title: 'Insurance',

          value: 'Manage',

        ),

      ],

    );

  }



  Widget _buildFamilyCard(BuildContext context) {

    return Container(

      width: double.infinity,

      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(20),

      ),

      child: Row(

        children: [

          Container(

            width: 52,

            height: 52,

            decoration: BoxDecoration(

              color: const Color(0xFFEBF4FF),

              borderRadius: BorderRadius.circular(16),

            ),

            child: const Icon(

              Icons.family_restroom_rounded,

              color: Color(0xFF007AFF),

            ),

          ),

          const SizedBox(width: 14),

          const Expanded(

            child: Column(

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Text(

                  'Family Members',

                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),

                ),

                SizedBox(height: 5),

                Text(

                  'Manage trusted family members and contacts.',

                  style: TextStyle(color: Colors.grey, fontSize: 12),

                ),

              ],

            ),

          ),

          IconButton(

            onPressed: () => context.go('/family'),

            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),

          ),

        ],

      ),

    );

  }



  Widget _buildVaultGrid(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.2,
      children: [
        _VaultCard(
          icon: Icons.folder_rounded,
          title: 'Secure Vault',
          subtitle: 'Important documents',
          onTap: () => context.go('/vault'),
        ),
        _VaultCard(
          icon: Icons.home_work_rounded,
          title: 'Properties',
          subtitle: 'Land & property',
          onTap: () => context.go('/vault?category=property'),
        ),
        _VaultCard(
          icon: Icons.account_balance_rounded,
          title: 'Bank & Finance',
          subtitle: 'Financial records',
          onTap: () => context.go('/vault?category=bank'),
        ),
        _VaultCard(
          icon: Icons.shield_rounded,
          title: 'Insurance',
          subtitle: 'Insurance policies',
          onTap: () => context.go('/vault?category=insurance'),
        ),
        _VaultCard(
          icon: Icons.trending_up_rounded,
          title: 'Investments',
          subtitle: 'Investment records',
          onTap: () => context.go('/vault?category=investment'),
        ),
        _VaultCard(
          icon: Icons.payments_rounded,
          title: 'Loans',
          subtitle: 'Liabilities',
          onTap: () => context.go('/vault?category=loan'),
        ),
      ],
    );
  }



  // Opens the dedicated death certificate screen.*

  Widget _buildDeathCertificateCard(BuildContext context) {

    return Material(

      color: Colors.white,

      borderRadius: BorderRadius.circular(20),

      child: InkWell(

        borderRadius: BorderRadius.circular(20),

        onTap: () => context.push('/death-verification'),

        child: Container(

          width: double.infinity,

          padding: const EdgeInsets.all(18),

          decoration: BoxDecoration(

            borderRadius: BorderRadius.circular(20),

            border: Border.all(color: const Color(0xFFD8E6FF)),

          ),

          child: Row(

            children: [

              Container(

                width: 54,

                height: 54,

                decoration: BoxDecoration(

                  color: const Color(0xFFEBF4FF),

                  borderRadius: BorderRadius.circular(16),

                ),

                child: const Icon(

                  Icons.assignment_ind_rounded,

                  color: Color(0xFF0052CC),

                  size: 28,

                ),

              ),

              const SizedBox(width: 14),

              const Expanded(

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [

                    Text(

                      'Death Certificate Verification',

                      style: TextStyle(

                        fontWeight: FontWeight.w800,

                        fontSize: 15,

                      ),

                    ),

                    SizedBox(height: 5),

                    Text(

                      'Submit a certificate for review to request '

                      'access to a linked family vault.',

                      style: TextStyle(

                        color: Colors.black54,

                        fontSize: 12,

                        height: 1.35,

                      ),

                    ),

                  ],

                ),

              ),

              const SizedBox(width: 8),

              const Icon(

                Icons.arrow_forward_ios_rounded,

                size: 17,

                color: Color(0xFF0052CC),

              ),

            ],

          ),

        ),

      ),

    );

  }



  Widget _buildEmergencyCard() {

    return Container(

      width: double.infinity,

      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(

        color: const Color(0xFFEAF4FF),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: const Color(0xFFBBD7FF)),

      ),

      child: const Row(

        children: [

          Icon(Icons.emergency_rounded, color: Colors.orange, size: 30),

          SizedBox(width: 14),

          Expanded(

            child: Column(

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Text(

                  'Emergency Access',

                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),

                ),

                SizedBox(height: 5),

                Text(

                  'Configure trusted contacts and emergency information.',

                  style: TextStyle(color: Colors.black54, fontSize: 12),

                ),

              ],

            ),

          ),

        ],

      ),

    );

  }

}



class _OverviewCard extends StatelessWidget {

  final IconData icon;

  final String title;

  final String value;



  const _OverviewCard({

    required this.icon,

    required this.title,

    required this.value,

  });



  @override

  Widget build(BuildContext context) {

    return Container(

      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(

        color: Colors.white,

        borderRadius: BorderRadius.circular(22),

        border: Border.all(color: const Color(0xFFE8EEF9)),

        boxShadow: const [

          BoxShadow(

            color: Color(0x080F172A),

            blurRadius: 16,

            offset: Offset(0, 5),

          ),

        ],

      ),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        mainAxisAlignment: MainAxisAlignment.center,

        children: [

          Icon(icon, color: const Color(0xFF007AFF), size: 26),

          const SizedBox(height: 9),

          Text(

            title,

            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),

          ),

          const SizedBox(height: 3),

          Text(

            value,

            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),

          ),

        ],

      ),

    );

  }

}



class _VaultCard extends StatelessWidget {

  final IconData icon;

  final String title;

  final String subtitle;

  final VoidCallback onTap;



  const _VaultCard({

    required this.icon,

    required this.title,

    required this.subtitle,

    required this.onTap,

  });



  @override

  Widget build(BuildContext context) {

    return Material(

      color: Colors.white,

      borderRadius: BorderRadius.circular(18),

      child: InkWell(

        onTap: onTap,

        borderRadius: BorderRadius.circular(18),

        child: Padding(

          padding: const EdgeInsets.all(16),

          child: Column(

            crossAxisAlignment: CrossAxisAlignment.start,

            mainAxisAlignment: MainAxisAlignment.center,

            children: [

              Container(

                width: 44,

                height: 44,

                decoration: BoxDecoration(

                  color: const Color(0xFFEBF4FF),

                  borderRadius: BorderRadius.circular(14),

                ),

                child: Icon(icon, color: const Color(0xFF007AFF)),

              ),

              const SizedBox(height: 12),

              Text(

                title,

                style: const TextStyle(

                  fontWeight: FontWeight.w800,

                  fontSize: 14,

                ),

              ),

              const SizedBox(height: 4),

              Text(

                subtitle,

                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),

              ),

            ],

          ),

        ),

      ),

    );

  }

}
