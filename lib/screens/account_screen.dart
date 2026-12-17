import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/customer_profile.dart';
import 'profile_editor_screen.dart';
import '../widgets/logout_flow.dart';
import '../services/auth_service.dart';
import '../services/customer_repository.dart';
import '../widgets/ronda_ui.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    this.onOrders,
    this.onRonda,
    this.onPlans,
    this.profileData,
    this.activePlan,
  });

  final VoidCallback? onOrders;
  final VoidCallback? onRonda;
  final VoidCallback? onPlans;
  final Map<String, dynamic>? profileData;
  final String? activePlan;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _customers = CustomerRepository();
  Future<void> _editProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    var data = widget.profileData;
    if (data == null) {
      try {
        data = await _customers.getProfile(
          await _customers.codeForUid(user.uid),
        );
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: rrAlertRed,
              content: Text('Could not load your profile. Please try again.'),
            ),
          );
        return;
      }
    }
    if (!mounted) return;
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileEditorScreen(
          initial: CustomerProfile.fromMap(
            data ?? {},
            fallbackName: user.displayName ?? '',
          ),
          email: user.email ?? '',
          onSave: AuthService().updateProfile,
        ),
      ),
    );
    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: rrDeepGreen,
          content: Text('Profile updated.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final profile = CustomerProfile.fromMap(
      widget.profileData ?? {},
      fallbackName: user?.displayName?.trim() ?? '',
    );
    final name = profile.name.isEmpty ? 'RefillRonda customer' : profile.name;
    final photo = profile.photo;

    return CustomScrollView(
      slivers: [
        const SliverAppBar(pinned: true, title: Text('Account')),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              RondaHero(
                eyebrow: 'MY PROFILE',
                title: name,
                subtitle: [
                  if (user?.email != null) user!.email!,
                  if (profile.phone.isNotEmpty) profile.phone,
                ].join('\n'),
                artwork: CircleAvatar(
                  radius: 30,
                  backgroundColor: rrMint,
                  backgroundImage: photo == null ? null : MemoryImage(photo),
                  child: photo != null
                      ? null
                      : Text(
                          name
                              .split(RegExp(r'\s+'))
                              .take(2)
                              .map(
                                (word) => word.characters.first.toUpperCase(),
                              )
                              .join(),
                          style: const TextStyle(
                            color: rrDeepGreen,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                child: FilledButton.icon(
                  onPressed: _editProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: rrDeepGreen,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: Color(0xFF7153AC),
                  ),
                  label: const Text('Edit profile'),
                ),
              ),
              if (profile.address.isNotEmpty) ...[
                const SizedBox(height: 16),
                _AccountPanel(
                  children: [
                    _AccountAction(
                      title: profile.isPrimaryAddress
                          ? 'Primary delivery address'
                          : 'Saved delivery address',
                      subtitle: profile.address,
                      icon: Icons.location_on_outlined,
                      accent: rrAlertBlue,
                      onTap: _editProfile,
                    ),
                  ],
                ),
              ],
              if (widget.onOrders != null ||
                  widget.onRonda != null ||
                  widget.onPlans != null) ...[
                const SizedBox(height: 24),
                const RondaSectionTitle('My refills'),
                const SizedBox(height: 10),
                _AccountPanel(
                  children: [
                    if (widget.onOrders != null)
                      _AccountAction(
                        icon: Icons.receipt_long_outlined,
                        accent: rrAlertBlue,
                        title: 'My orders',
                        onTap: widget.onOrders!,
                      ),
                    if (widget.onRonda != null)
                      _AccountAction(
                        icon: Icons.recycling_rounded,
                        accent: const Color(0xFF237A43),
                        title: 'Bottles & rewards',
                        onTap: widget.onRonda!,
                      ),
                    if (widget.onPlans != null)
                      _AccountAction(
                        icon: Icons.calendar_month_outlined,
                        accent: const Color(0xFFA36207),
                        title: 'Subscription',
                        subtitle: widget.activePlan ?? 'Explore monthly plans',
                        onTap: widget.onPlans!,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () => showLogoutFlow(context),
                  icon: const Icon(Icons.logout, color: rrAlertRed),
                  label: const Text('Log out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: rrGreen,
                    side: const BorderSide(color: Color(0xFFC2DAD2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xFFE0EBE6)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, item) in children.indexed) ...[
          if (i != 0) const Divider(indent: 72, endIndent: 16, height: 1),
          item,
        ],
      ],
    ),
  );
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.title,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.10),
            foregroundColor: accent,
            child: Icon(icon, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: rrInk,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Color(0xFF536C62),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.chevron_right_rounded, size: 20, color: accent),
        ],
      ),
    ),
  );
}
