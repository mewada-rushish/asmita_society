import 'package:flutter/material.dart';
import '../constants/design_system.dart';

/// Unified Gate/Desk/Shift Duty Check-In bar used across Guard, Receptionist,
/// and Facility Staff dashboards.
class AsmitaDutyCheckinCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isOnDuty;
  final VoidCallback onPressed;

  const AsmitaDutyCheckinCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.isOnDuty = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconBgColor = isOnDuty
        ? AsmitaPalette.successGreen.withValues(alpha: 0.12)
        : (isDark
            ? Colors.white.withValues(alpha: 0.1)
            : AsmitaPalette.deepNavy.withValues(alpha: 0.1));
    final iconColor = isOnDuty
        ? AsmitaPalette.successGreen
        : (isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.qr_code_scanner_rounded,
              color: iconColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.5,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: isOnDuty
                  ? AsmitaPalette.actionRed
                  : AsmitaPalette.deepNavy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isOnDuty ? 'Check Out' : 'Check In',
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
