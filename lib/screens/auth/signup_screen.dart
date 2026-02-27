// ============================================================================
// ⚠️ THIS SCREEN IS NOT CURRENTLY BEING USED IN THE APP ⚠️
// ============================================================================
//
// REASON: Registration is now handled via the Mychanic website
// URL: https://mychanic-site.vercel.app/register
//
// When users press "Sign Up" on the login screen, they are redirected to
// the website registration page instead of using this in-app signup flow.
//
// CHANGES MADE:
// - Signup route removed from app_router.dart
// - Login screen now uses url_launcher to open website registration
// - This file is kept for reference only and is NOT imported anywhere
//
// TO RESTORE IN-APP REGISTRATION:
// 1. Uncomment the code below
// 2. Uncomment the signup route in lib/utils/app_router.dart
// 3. Update login screen to navigate to '/signup' instead of opening URL
// 4. Verify all dependencies and services are still functional
//
// DATE DISABLED: December 10, 2025
// ============================================================================

/*

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../models/enums.dart';
import '../../utils/app_theme.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/loading_button.dart';
import '../../services/invite_code_service.dart';
import '../../services/auth_service.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pageController = PageController();
  int _currentPage = 0;

  // Invite Code
  final _inviteCodeController = TextEditingController();
  bool _isValidatingCode = false;
  bool _codeValidated = false;
  String? _codeError;

  // Personal Information
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // Shop Information
  final _shopNameController = TextEditingController();
  final _shopCodeController = TextEditingController();
  final _addressController = TextEditingController();
  
  // Local error handling for signup (prevents navigation on error)
  String? _signupError;
  bool _isSigningUp = false;
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _zipCodeController = TextEditingController();
  final _countryController = TextEditingController(text: 'United States');
  final _phoneController = TextEditingController();
  final _shopEmailController = TextEditingController();

  @override
  void dispose() {
    _pageController.dispose();
    _inviteCodeController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _shopNameController.dispose();
    _shopCodeController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipCodeController.dispose();
    _countryController.dispose();
    _phoneController.dispose();
    _shopEmailController.dispose();
    super.dispose();
  }

  Future<void> _validateInviteCode() async {
    final l10n = AppLocalizations.of(context)!;
    final code = _inviteCodeController.text.trim();
    
    if (code.isEmpty) {
      setState(() {
        _codeError = l10n.pleaseEnterCode;
        _codeValidated = false;
      });
      return;
    }

    setState(() {
      _isValidatingCode = true;
      _codeError = null;
    });

    try {
      final validation = await InviteCodeService.validateCode(code);
      
      setState(() {
        _isValidatingCode = false;
        if (validation.isValid) {
          _codeValidated = true;
          _codeError = null;
        } else {
          _codeValidated = false;
          _codeError = validation.errorMessage ?? l10n.inviteCodeRequired;
        }
      });
    } catch (e) {
      setState(() {
        _isValidatingCode = false;
        _codeValidated = false;
        _codeError = l10n.tryAgain;
      });
    }
  }

  // DISABLED: Multi-step signup - now using single page
  // void _nextPage() async {
  //   if (_currentPage == 0) {
  //     // Validate invite code first
  //     if (!_codeValidated) {
  //       await _validateInviteCode();
  //       if (!_codeValidated) {
  //         return; // Don't proceed if code is invalid
  //       }
  //     }
  //     
  //     // Then validate form
  //     if (_formKey.currentState!.validate()) {
  //       _pageController.nextPage(
  //         duration: const Duration(milliseconds: 300),
  //         curve: Curves.easeInOut,
  //       );
  //     }
  //   }
  // }

  void _previousPage() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _handleSignup() async {
    // Clear previous errors
    setState(() {
      _signupError = null;
    });

    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Validate shop code
    if (_shopCodeController.text.trim().isEmpty) {
      setState(() {
        _signupError = 'Please enter your shop code';
      });
      return;
    }

    // Show loading state (local, not global)
    setState(() {
      _isSigningUp = true;
      _signupError = null;
    });

    try {
      // Call auth service DIRECTLY (not through provider) to avoid global state updates
      final authState = await AuthService.signUpShop(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        shopName: '', // Not used - shop already exists
        address: '', // Not used - shop already exists
        city: '', // Not used - shop already exists
        state: '', // Not used - shop already exists
        zipCode: '', // Not used - shop already exists
        country: '', // Not used - shop already exists
        phoneNumber: null, // Can be added later
        shopEmail: null, // Not used
        inviteCode: null, // Old system, not used
        shopCode: _shopCodeController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _isSigningUp = false;
      });

      if (authState.isAuthenticated) {
        // Success! Update global auth state and let router redirect
        ref.read(authProvider.notifier).state = authState;
        // Router will automatically redirect to home screen
      } else {
        // Display error locally without updating global state
        setState(() {
          final l10n = AppLocalizations.of(context)!;
          _signupError = authState.errorMessage ?? l10n.tryAgain;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSigningUp = false;
          _signupError = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          color: AppTheme.primaryColor,
          onPressed: _isSigningUp ? null : () {
            context.pop();
          },
        ),
        title: Text(
          l10n.createAccount,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: AppTheme.darkGray,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // REMOVED: Progress Indicator (no longer needed for single page)
            
            // Page Content
            Expanded(
              child: _buildSignupPage(),
            ),

            // Error Message (if any) - Using local state
            if (_signupError != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade600, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _signupError!,
                        style: TextStyle(
                          color: Colors.red.shade600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        setState(() {
                          _signupError = null;
                        });
                      },
                      color: Colors.red.shade600,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),

            // Navigation Buttons
            Container(
              padding: const EdgeInsets.all(24),
              child: LoadingButton(
                onPressed: _isSigningUp ? null : _handleSignup,
                isLoading: _isSigningUp,
                child: Text(
                  l10n.createAccountButton,
                  style: const TextStyle(
                    fontSize: 16,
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

  Widget _buildSignupPage() {
    final l10n = AppLocalizations.of(context)!;
    
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.createAccount,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.appName,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: AppTheme.mediumGray,
              ),
            ),
            const SizedBox(height: 12),
            // Required field indicator
            Row(
              children: [
                Text(
                  '* ',
                  style: TextStyle(
                    color: Colors.red.shade600,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Indicates required field',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.mediumGray,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Shop Code (REQUIRED) - First field since it determines which shop they join
            CustomTextField(
              controller: _shopCodeController,
              labelText: '${l10n.shopCode} *',
              hintText: l10n.mobXxxxxHint,
              prefixIcon: Icons.confirmation_number_outlined,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.pleaseFillAllFields;
                }
                final cleaned = value.replaceAll('-', '');
                if (cleaned.length < 4) {
                  return l10n.pleaseFillAllFields;
                }
                return null;
              },
              onChanged: (value) {
                // Keep only uppercase letters, numbers, and dashes
                String filtered = value.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9\-]'), '');
                
                // Auto-format with dash after 3 characters (MOB-XXXXX format)
                // Remove existing dashes first to reformat
                String cleaned = filtered.replaceAll('-', '');
                if (cleaned.length > 3) {
                  filtered = '${cleaned.substring(0, 3)}-${cleaned.substring(3)}';
                } else {
                  filtered = cleaned;
                }
                
                if (filtered != value) {
                  _shopCodeController.value = _shopCodeController.value.copyWith(
                    text: filtered,
                    selection: TextSelection.collapsed(offset: filtered.length),
                  );
                }
              },
            ),

            const SizedBox(height: 8),
            
            // Help text for shop code
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Don\'t have a shop code? Contact your account owner to get one.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.mediumGray,
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // First Name (optional)
            CustomTextField(
              controller: _firstNameController,
              labelText: l10n.firstName,
              hintText: '${l10n.enterFirstName} (${l10n.optional})',
              prefixIcon: Icons.person_outline,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),

            const SizedBox(height: 16),

            // Last Name (optional)
            CustomTextField(
              controller: _lastNameController,
              labelText: l10n.lastName,
              hintText: '${l10n.enterLastName} (${l10n.optional})',
              prefixIcon: Icons.person_outline,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),

            const SizedBox(height: 16),

            // Email
            CustomTextField(
              controller: _emailController,
              labelText: '${l10n.email} *',
              hintText: l10n.enterEmailAddress,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: Icons.email_outlined,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.pleaseEnterEmail;
                }
                if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                  return l10n.pleaseEnterValidEmail;
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            // Password
            CustomTextField(
              controller: _passwordController,
              labelText: '${l10n.password} *',
              hintText: l10n.enterPassword,
              obscureText: _obscurePassword,
              prefixIcon: Icons.lock_outlined,
              textInputAction: TextInputAction.next,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return l10n.pleaseEnterPassword;
                }
                if (value.length < 6) {
                  return l10n.passwordMinLength;
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            // Confirm Password
            CustomTextField(
              controller: _confirmPasswordController,
              labelText: '${l10n.confirmPassword} *',
              hintText: l10n.confirmPassword,
              obscureText: _obscureConfirmPassword,
              prefixIcon: Icons.lock_outlined,
              textInputAction: TextInputAction.done,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
                onPressed: () {
                  setState(() {
                    _obscureConfirmPassword = !_obscureConfirmPassword;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return l10n.confirmPassword;
                }
                if (value != _passwordController.text) {
                  return l10n.passwordsDoNotMatch;
                }
                return null;
              },
            ),
            
            const SizedBox(height: 24),

            // Terms and Conditions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.lightGray.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'By creating an account, you agree to our Terms of Service and Privacy Policy.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.mediumGray,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

*/
