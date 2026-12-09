import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/design_system.dart';
import '../../../core/navigation/app_transitions.dart';
import '../../../core/widgets/app_button.dart';
import '../data/repositories/auth_repository.dart';
import 'root_screen.dart';

class InviteRequestRequiredScreen extends StatefulWidget {
  final String mobile;
  final int? societyId;
  final String? societyName;
  final String? fullName;
  final String? message;

  const InviteRequestRequiredScreen({
    super.key,
    required this.mobile,
    this.societyId,
    this.societyName,
    this.fullName,
    this.message,
  });

  @override
  State<InviteRequestRequiredScreen> createState() =>
      _InviteRequestRequiredScreenState();
}

class _InviteRequestRequiredScreenState
    extends State<InviteRequestRequiredScreen> {
  bool _isSubmitting = false;
  bool _requestSent = false;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _submitRequest() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final repo = context.read<AuthRepository>();
      final res = await repo.requestNewInvite(
        mobile: widget.mobile,
        societyId: widget.societyId,
        requestType: 'REACTIVATION',
        fullName: widget.fullName,
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _requestSent = true;
        _statusMessage = res['message']?.toString() ??
            'Your reactivation and new invite request has been sent to your administrator.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.primary,
      body: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              children: [
                SizedBox(height: topPadding + 40),
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    _requestSent
                        ? Icons.mark_email_read_rounded
                        : Icons.person_off_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _requestSent ? 'Request Sent' : 'Account Inactive',
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (widget.societyName != null &&
                    widget.societyName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.societyName!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      24,
                      32,
                      24,
                      bottomPadding + 24,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AsmitaPalette.surfaceDark
                          : Colors.white,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _requestSent
                              ? 'Administrator Notified'
                              : 'Access Currently Disabled',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AsmitaPalette.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _requestSent
                              ? (_statusMessage ??
                                  'Your administrator has received your request and will send you a fresh invite link once reactivated.')
                              : (widget.message ??
                                  'Your account is currently disabled or your invite has expired. Request a new invite link from your administrator to regain access.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            height: 1.5,
                            color: AsmitaPalette.textSecondary(context),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE21F26).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE21F26).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: Color(0xFFE21F26),
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        const SizedBox(height: 24),
                        if (!_requestSent)
                          AppButton(
                            label: _isSubmitting
                                ? 'Sending Request...'
                                : 'Request New Invite Link',
                            isLoading: _isSubmitting,
                            onPressed: _isSubmitting ? null : _submitRequest,
                          ),
                        if (!_requestSent) const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context, rootNavigator: true)
                                .pushAndRemoveUntil(
                              AsmitaPageTransitions.adaptiveRoute(
                                builder: (_) => const RootScreen(),
                              ),
                              (route) => false,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            side: BorderSide(
                              color: isDark
                                  ? AsmitaPalette.borderGreyDark
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Text(
                            'Back to Login',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AsmitaPalette.textPrimary(context),
                            ),
                          ),
                        ),
                      ],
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
