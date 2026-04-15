// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:go_router/go_router.dart';
// import '../../l10n/app_localizations.dart';
// import 'dart:async';
// import '../../providers/auth_provider.dart';
// import '../../utils/app_theme.dart';
// import '../../widgets/loading_button.dart';

// class EmailVerificationScreen extends ConsumerStatefulWidget {
//   final String email;

//   const EmailVerificationScreen({super.key, required this.email});

//   @override
//   ConsumerState<EmailVerificationScreen> createState() =>
//       _EmailVerificationScreenState();
// }

// class _EmailVerificationScreenState
//     extends ConsumerState<EmailVerificationScreen> {
//   final _otpController = TextEditingController();
//   final _otpFocusNode = FocusNode();

//   bool _isVerifying = false;
//   String? _errorMessage;
//   bool _canResend = false;
//   int _resendCountdown = 60;
//   Timer? _countdownTimer;

//   @override
//   void initState() {
//     super.initState();
//     _startResendCountdown();
//   }

//   @override
//   void dispose() {
//     _otpController.dispose();
//     _otpFocusNode.dispose();
//     _countdownTimer?.cancel();
//     super.dispose();
//   }

//   void _startResendCountdown() {
//     setState(() {
//       _canResend = false;
//       _resendCountdown = 60;
//     });

//     _countdownTimer?.cancel();
//     _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
//       setState(() {
//         if (_resendCountdown > 0) {
//           _resendCountdown--;
//         } else {
//           _canResend = true;
//           timer.cancel();
//         }
//       });
//     });
//   }

//   Future<void> _handleVerification() async {
//     final l10n = AppLocalizations.of(context)!;
//     final code = _otpController.text.trim();

//     if (code.length != 6) {
//       setState(() {
//         _errorMessage = l10n.enterComplete6DigitCode;
//       });
//       return;
//     }

//     setState(() {
//       _isVerifying = true;
//       _errorMessage = null;
//     });

//     final success = await ref
//         .read(authProvider.notifier)
//         .verifyEmail(email: widget.email, otp: code);

//     if (mounted) {
//       setState(() {
//         _isVerifying = false;
//       });

//       if (success) {
//         // Show success message
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text(l10n.emailVerifiedSuccess),
//             backgroundColor: Colors.green,
//           ),
//         );

//         // Clear pending verification flag
//         ref.read(authProvider.notifier).getPendingVerificationEmail();

//         // Navigate to home
//         context.go('/');
//       } else {
//         setState(() {
//           _errorMessage =
//               ref.read(authProvider).errorMessage ??
//               l10n.invalidVerificationCode;
//         });
//       }
//     }
//   }

//   Future<void> _handleResend() async {
//     if (!_canResend) return;

//     final l10n = AppLocalizations.of(context)!;
//     final success = await ref
//         .read(authProvider.notifier)
//         .resendVerificationCode(widget.email);

//     if (mounted) {
//       if (success) {
//         _startResendCountdown();
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text(l10n.verificationCodeSentSuccess),
//             backgroundColor: Colors.green,
//           ),
//         );
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text(l10n.failedToResendCode),
//             backgroundColor: Colors.red,
//           ),
//         );
//       }
//     }
//   }

//   void _handlePaste(String text) {
//     // Remove any non-digit characters
//     final digits = text.replaceAll(RegExp(r'\D'), '');

//     if (digits.length >= 6) {
//       _otpController.text = digits.substring(0, 6);

//       // Auto-verify after paste
//       _handleVerification();
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final l10n = AppLocalizations.of(context)!;

//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back),
//           onPressed: () => context.pop(),
//         ),
//       ),
//       body: SafeArea(
//         child: SingleChildScrollView(
//           keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
//           padding: const EdgeInsets.all(24.0),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               const SizedBox(height: 20),

//               // Icon
//               Center(
//                 child: Container(
//                   width: 100,
//                   height: 100,
//                   decoration: BoxDecoration(
//                     color: AppTheme.primaryColor.withOpacity(0.1),
//                     shape: BoxShape.circle,
//                   ),
//                   child: Icon(
//                     Icons.email_outlined,
//                     size: 50,
//                     color: AppTheme.primaryColor,
//                   ),
//                 ),
//               ),

//               const SizedBox(height: 32),

//               // Title
//               Text(
//                 l10n.verifyEmail,
//                 style: Theme.of(context).textTheme.headlineLarge?.copyWith(
//                   fontWeight: FontWeight.bold,
//                   color: AppTheme.darkGray,
//                 ),
//                 textAlign: TextAlign.center,
//               ),

//               const SizedBox(height: 16),

//               // Description
//               Text(
//                 l10n.verificationCodeSent,
//                 style: Theme.of(
//                   context,
//                 ).textTheme.bodyLarge?.copyWith(color: AppTheme.mediumGray),
//                 textAlign: TextAlign.center,
//               ),

//               const SizedBox(height: 8),

//               Text(
//                 widget.email,
//                 style: Theme.of(context).textTheme.bodyLarge?.copyWith(
//                   color: AppTheme.darkGray,
//                   fontWeight: FontWeight.w600,
//                 ),
//                 textAlign: TextAlign.center,
//               ),

//               const SizedBox(height: 48),

//               // OTP Input Field
//               Container(
//                 width: 280,
//                 child: TextFormField(
//                   controller: _otpController,
//                   focusNode: _otpFocusNode,
//                   keyboardType: TextInputType.number,
//                   textAlign: TextAlign.center,
//                   maxLength: 6,
//                   inputFormatters: [
//                     FilteringTextInputFormatter.digitsOnly,
//                     LengthLimitingTextInputFormatter(6),
//                   ],
//                   style: const TextStyle(
//                     fontSize: 32,
//                     fontWeight: FontWeight.bold,
//                     color: Colors.black,
//                     letterSpacing: 8,
//                   ),
//                   decoration: InputDecoration(
//                     counterText: '',
//                     filled: true,
//                     fillColor: AppTheme.lightGray.withOpacity(0.3),
//                     border: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: BorderSide.none,
//                     ),
//                     enabledBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: BorderSide(
//                         color: AppTheme.lightGray,
//                         width: 1,
//                       ),
//                     ),
//                     focusedBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: BorderSide(
//                         color: AppTheme.primaryColor,
//                         width: 2,
//                       ),
//                     ),
//                     errorBorder: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                       borderSide: const BorderSide(color: Colors.red, width: 2),
//                     ),
//                     hintText: l10n.enterSixDigitCode,
//                     hintStyle: TextStyle(
//                       fontSize: 32,
//                       fontWeight: FontWeight.bold,
//                       color: Colors.grey.shade400,
//                       letterSpacing: 8,
//                     ),
//                   ),
//                   onChanged: (value) {
//                     setState(() {
//                       _errorMessage = null;
//                     });

//                     // Auto-verify when 6 digits are entered
//                     if (value.length == 6) {
//                       _otpFocusNode.unfocus();
//                       _handleVerification();
//                     }
//                   },
//                   onFieldSubmitted: (value) {
//                     if (value.length == 6) {
//                       _handleVerification();
//                     }
//                   },
//                   onTap: () {
//                     // Handle paste
//                     if (_otpController.text.length > 6) {
//                       _handlePaste(_otpController.text);
//                     }
//                   },
//                 ),
//               ),

//               const SizedBox(height: 32),

//               // Error Message
//               if (_errorMessage != null)
//                 Container(
//                   padding: const EdgeInsets.all(12),
//                   decoration: BoxDecoration(
//                     color: Colors.red.shade50,
//                     borderRadius: BorderRadius.circular(8),
//                     border: Border.all(color: Colors.red.shade200),
//                   ),
//                   child: Row(
//                     children: [
//                       Icon(
//                         Icons.error_outline,
//                         color: Colors.red.shade600,
//                         size: 20,
//                       ),
//                       const SizedBox(width: 8),
//                       Expanded(
//                         child: Text(
//                           _errorMessage!,
//                           style: TextStyle(
//                             color: Colors.red.shade600,
//                             fontSize: 14,
//                           ),
//                         ),
//                       ),
//                       IconButton(
//                         icon: const Icon(Icons.close, size: 18),
//                         onPressed: () {
//                           setState(() {
//                             _errorMessage = null;
//                           });
//                         },
//                         color: Colors.red.shade600,
//                         padding: EdgeInsets.zero,
//                         constraints: const BoxConstraints(),
//                       ),
//                     ],
//                   ),
//                 ),

//               const SizedBox(height: 24),

//               // Verify Button
//               LoadingButton(
//                 onPressed: _handleVerification,
//                 isLoading: _isVerifying,
//                 child: Text(
//                   l10n.verifyEmailButton,
//                   style: const TextStyle(
//                     fontSize: 16,
//                     fontWeight: FontWeight.w600,
//                   ),
//                 ),
//               ),

//               const SizedBox(height: 24),

//               // Resend Code
//               Center(
//                 child: Column(
//                   children: [
//                     Text(
//                       l10n.didntReceiveCode,
//                       style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//                         color: AppTheme.mediumGray,
//                       ),
//                     ),
//                     const SizedBox(height: 8),
//                     if (_canResend)
//                       TextButton(
//                         onPressed: _handleResend,
//                         child: Text(
//                           l10n.resendCode,
//                           style: TextStyle(
//                             color: AppTheme.primaryColor,
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),
//                       )
//                     else
//                       Text(
//                         l10n.resendCodeIn(_resendCountdown),
//                         style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//                           color: AppTheme.mediumGray,
//                         ),
//                       ),
//                   ],
//                 ),
//               ),

//               const SizedBox(height: 32),

//               // Help Text
//               Container(
//                 padding: const EdgeInsets.all(16),
//                 decoration: BoxDecoration(
//                   color: AppTheme.lightGray.withOpacity(0.3),
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Row(
//                       children: [
//                         Icon(
//                           Icons.info_outline,
//                           size: 20,
//                           color: AppTheme.primaryColor,
//                         ),
//                         const SizedBox(width: 8),
//                         Text(
//                           'Verification Tips',
//                           style: Theme.of(context).textTheme.titleSmall
//                               ?.copyWith(fontWeight: FontWeight.w600),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 12),
//                     _buildTipText(l10n.checkSpamFolder),
//                     const SizedBox(height: 4),
//                     _buildTipText(l10n.correctEmailError),
//                     const SizedBox(height: 4),
//                     _buildTipText(l10n.codeExpiresError),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildTipText(String text) {
//     return Text(
//       text,
//       style: Theme.of(
//         context,
//       ).textTheme.bodySmall?.copyWith(color: AppTheme.mediumGray),
//     );
//   }
// }
