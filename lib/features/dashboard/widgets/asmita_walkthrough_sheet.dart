import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/design_system.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../../core/utils/property_role_resolver.dart';

class _WalkthroughStep {
  final IconData icon;
  final String title;
  final String description;

  const _WalkthroughStep({
    required this.icon,
    required this.title,
    required this.description,
  });
}

class AsmitaWalkthrough {
  static Future<void> showIfFirstTime(
    BuildContext context, {
    required String role,
    bool isIndustrial = true,
  }) async {
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      isIndustrial: isIndustrial,
    );
    final key = 'has_seen_walkthrough_$normalized';
    final storage = SecureStorageService();
    final seen = await storage.read(key: key);
    if (seen == 'true' || !context.mounted) return;

    await storage.write(key: key, value: 'true');
    if (!context.mounted) return;

    final steps = _stepsForRole(normalized);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _WalkthroughDialog(steps: steps),
    );
  }

  static List<_WalkthroughStep> _stepsForRole(String normalizedRole) {
    if (normalizedRole == 'guard' || normalizedRole == 'receptionist') {
      return const [
        _WalkthroughStep(
          icon: Icons.verified_user_rounded,
          title: 'Live Gate & Lobby Queue',
          description:
              'Track incoming walk-ins, pre-approved VIPs, and delivery arrivals in real time.',
        ),
        _WalkthroughStep(
          icon: Icons.qr_code_scanner_rounded,
          title: 'Scan QR & Verify Passes',
          description:
              'Use the QR scanner to check visitors in and out or record employee gate movements.',
        ),
        _WalkthroughStep(
          icon: Icons.history_rounded,
          title: 'Gate Records & Search',
          description:
              'Review complete gate logs and search across visitors and staff anytime.',
        ),
      ];
    }

    if (normalizedRole == 'owner' ||
        normalizedRole == 'tenant' ||
        normalizedRole == 'resident') {
      return const [
        _WalkthroughStep(
          icon: Icons.home_rounded,
          title: 'Your Society Dashboard',
          description:
              'Stay updated with gate alerts, notices, and quick actions from one place.',
        ),
        _WalkthroughStep(
          icon: Icons.qr_code_2_rounded,
          title: 'Pre-Approve Guests',
          description:
              'Generate instant digital visitor passes and receive live gate approval popups.',
        ),
        _WalkthroughStep(
          icon: Icons.meeting_room_rounded,
          title: 'Services & Community',
          description:
              'Book shared amenities, connect with neighbors, and manage your Gate Records.',
        ),
      ];
    }

    // Director / Employee / HR / Facility
    return const [
      _WalkthroughStep(
        icon: Icons.dashboard_rounded,
        title: 'Smart Workplace Dashboard',
        description:
            'Monitor live visitor arrivals, gate status, and quick actions at a glance.',
      ),
      _WalkthroughStep(
        icon: Icons.qr_code_2_rounded,
        title: 'Visitor Passes & Approvals',
        description:
            'Pre-approve guests in seconds and respond to instant walk-in approval popups.',
      ),
      _WalkthroughStep(
        icon: Icons.badge_rounded,
        title: 'HR Hub & Gate Attendance',
        description:
            'Track QR check-in/out logs, view monthly attendance calendars, and manage directory & notices.',
      ),
      _WalkthroughStep(
        icon: Icons.swap_horiz_rounded,
        title: 'Department Delegation',
        description:
            'Delegate visitor approval authority to a colleague whenever you are away.',
      ),
    ];
  }
}

class _WalkthroughDialog extends StatefulWidget {
  final List<_WalkthroughStep> steps;

  const _WalkthroughDialog({required this.steps});

  @override
  State<_WalkthroughDialog> createState() => _WalkthroughDialogState();
}

class _WalkthroughDialogState extends State<_WalkthroughDialog> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final isLast = _index == widget.steps.length - 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Quick Tour (${_index + 1}/${widget.steps.length})',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AsmitaPalette.textTertiary(context),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Skip',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AsmitaPalette.textSecondary(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AsmitaPalette.subtleAccent(context),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                step.icon,
                size: 30,
                color: AsmitaPalette.primary(context),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              step.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AsmitaPalette.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              step.description,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                height: 1.5,
                color: AsmitaPalette.textSecondary(context),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.steps.length,
                (i) => Container(
                  width: i == _index ? 18 : 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == _index
                        ? AsmitaPalette.deepNavy
                        : AsmitaPalette.border(context),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (isLast) {
                    Navigator.of(context).pop();
                  } else {
                    setState(() => _index++);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AsmitaPalette.deepNavy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isLast ? 'Get Started' : 'Next',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
