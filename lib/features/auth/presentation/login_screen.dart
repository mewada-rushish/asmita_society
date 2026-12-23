import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/design_system.dart';
import '../../../core/widgets/asmita_toast.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/navigation/app_transitions.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _isValid = false;
  bool _isDirty = false;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(() {
      setState(() {
        _isDirty = _phoneController.text.isNotEmpty;
        _isValid = _phoneController.text.length == 10;
      });
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _submitPhone() {
    if (_isValid) {
      FocusScope.of(context).unfocus();
      context.read<AuthBloc>().add(AuthInitiateRequested(mobile: _phoneController.text));
    } else {
      // Replaced inline text error with a dynamic toast
      AsmitaToast.show(
        context,
        message: 'Please enter a valid 10-digit mobile number.',
        type: AsmitaToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputTextColor = isDark ? AsmitaPalette.textDarkModeMain : AsmitaPalette.textDark;
    final dividerColor = isDark ? AsmitaPalette.borderGreyDark : Colors.grey.shade300;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.primary,
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (!context.mounted) return;
          if (state is AuthOtpSent) {
            // Added Success Toast
            AsmitaToast.show(
              context,
              message: 'Secure OTP sent to +91 ${state.mobile}',
              type: AsmitaToastType.success,
            );
            Navigator.push(
              context,
              AsmitaPageTransitions.adaptiveRoute(
                builder: (_) => BlocProvider.value(
                  value: context.read<AuthBloc>(),
                  child: OtpScreen(phoneNumber: state.mobile),
                ),
              ),
            );
          } else if (state is AuthError) {
            // Replaced SnackBar with Error Toast
            AsmitaToast.show(
              context,
              message: state.message,
              type: AsmitaToastType.error,
            );
          }
        },
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: topPadding + 30.0, bottom: 30.0),
                    child: Center(
                      child: Image.asset(
                        'assets/images/lock_icon.png', 
                        height: 225, 
                        width: 225,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(Icons.lock_rounded, color: Colors.white, size: 180);
                        },
                      ),
                    ),
                  ),
                ),
                Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 24,
                      right: 24,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.4), 
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                      ),
                      padding: EdgeInsets.only(
                        left: 24.0,
                        right: 24.0,
                        top: 48.0,
                        bottom: bottomPadding > 0 ? bottomPadding + 16.0 : 32.0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome Back!',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800, 
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Please enter your phone number or email address and continue My AsmitA app.',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 40),
                          Text(
                            'Phone Number',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isDirty && !_isValid ? Theme.of(context).colorScheme.error.withValues(alpha: 0.5) : Theme.of(context).dividerColor,
                              ),
                            ),
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('🇮🇳', style: TextStyle(fontSize: 20)),
                                      const SizedBox(width: 8),
                                      Text(
                                        '+91',
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          color: inputTextColor,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(Icons.keyboard_arrow_down_rounded, color: inputTextColor, size: 20),
                                      const SizedBox(width: 16),
                                      Container(height: 24, width: 1, color: dividerColor),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Semantics(
                                    label: 'Phone number input field',
                                    hint: 'Enter your 10-digit mobile number',
                                    child: TextField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      scrollPadding: const EdgeInsets.only(bottom: 120),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        color: inputTextColor,
                                      ),
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        filled: false,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding: EdgeInsets.symmetric(vertical: 16),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),
                          BlocBuilder<AuthBloc, AuthState>(
                            builder: (context, state) {
                              final isLoading = state is AuthLoading;
                              final buttonActive = _isDirty; // Active color once typing starts
                              final primaryColor = Theme.of(context).colorScheme.primary;
                              return Semantics(
                                button: true,
                                label: 'Login Button',
                                hint: isLoading ? 'Logging in' : (buttonActive ? 'Tap to login' : 'Enter a valid phone number to login'),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: AppButton(
                                    style: AppButtonStyle.custom,
                                    height: 56,
                                    borderRadius: 16,
                                    backgroundColor: buttonActive
                                        ? primaryColor
                                        : primaryColor.withValues(alpha: 0.38),
                                    foregroundColor: Colors.white,
                                    isLoading: isLoading,
                                    onPressed: _submitPhone,
                                    icon: const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    label: 'Login',
                                    textStyle: TextStyle(
                                      fontFamily: 'Montserrat',
                                      color: buttonActive ? Colors.white : Colors.white.withValues(alpha: 0.85),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ],
        ),
      ),
    );
  }
}