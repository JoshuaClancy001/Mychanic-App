import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/enums.dart';
import '../../models/shop.dart';
import '../../providers/auth_provider.dart';
import '../../services/invite_service.dart';
import '../../utils/app_theme.dart';

class InviteUserScreen extends ConsumerStatefulWidget {
  const InviteUserScreen({super.key});

  @override
  ConsumerState<InviteUserScreen> createState() => _InviteUserScreenState();
}

class _InviteUserScreenState extends ConsumerState<InviteUserScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  UserRole _selectedRole = UserRole.technician;
  String? _selectedShopId;
  bool _isLoading = false;
  String? _errorMessage;
  bool _inviteSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  List<UserRole> _allowedRoles(UserRole currentRole) {
    if (currentRole == UserRole.admin) {
      return [UserRole.manager, UserRole.technician];
    }
    return [UserRole.technician];
  }

  Future<void> _sendInvite() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    final currentShop = ref.read(currentShopProvider);

    final shopId = _selectedShopId ?? currentShop?.id;

    if (currentUser == null || shopId == null) {
      setState(
        () => _errorMessage =
            'Unable to read your account info. Please sign in again.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final error = await InviteService.sendInvite(
      email: _emailController.text.trim(),
      role: _selectedRole,
      shopId: shopId,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      setState(() => _inviteSent = true);
    } else {
      setState(() => _errorMessage = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final currentShop = ref.watch(currentShopProvider);

    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Seed the selected shop to the user's current shop on first build.
    if (_selectedShopId == null && currentShop != null) {
      _selectedShopId = currentShop.id;
    }

    final allowedRoles = _allowedRoles(currentUser.role);
    if (!allowedRoles.contains(_selectedRole)) {
      _selectedRole = allowedRoles.first;
    }

    // Admins see a full shop list; managers are locked to their current shop.
    final shopsAsync = currentUser.isAdmin ? ref.watch(allShopsProvider) : null;

    return Scaffold(
      backgroundColor: AppTheme.backgroundGray,
      appBar: AppBar(
        title: const Text('Invite User'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: _inviteSent
            ? _buildSuccessState(context, shopsAsync)
            : _buildForm(context, currentUser, allowedRoles, shopsAsync),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    dynamic currentUser,
    List<UserRole> allowedRoles,
    AsyncValue<List<Shop>>? shopsAsync,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.mychanicBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.mychanicBlue.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: AppTheme.mychanicBlue,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      currentUser.isAdmin
                          ? 'As an admin, you can invite managers and technicians to any shop.'
                          : 'As a manager, you can invite technicians to your shop.',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.mychanicBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Shop Picker (admins only) ──────────────────────────────────
            if (shopsAsync != null) ...[
              _label('Shop'),
              const SizedBox(height: 8),
              shopsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                error: (_, __) => const Text(
                  'Could not load shops.',
                  style: TextStyle(color: Colors.red, fontSize: 13),
                ),
                data: (shops) {
                  if (shops.isEmpty) {
                    return const Text(
                      'No shops available.',
                      style: TextStyle(
                        color: AppTheme.mediumGray,
                        fontSize: 13,
                      ),
                    );
                  }
                  return DropdownButtonFormField<String>(
                    value:
                        _selectedShopId != null &&
                            shops.any((s) => s.id == _selectedShopId)
                        ? _selectedShopId
                        : shops.first.id,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.lightGray),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.lightGray),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppTheme.mychanicBlue,
                          width: 1.5,
                        ),
                      ),
                    ),
                    items: shops
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedShopId = v);
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
            ],

            // ─────────────────────────────────────────────────────────────
            _label('Email Address'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: 'name@example.com',
                prefixIcon: const Icon(Icons.email_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter an email address';
                }
                final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                if (!emailRegex.hasMatch(v.trim())) {
                  return 'Please enter a valid email address';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            _label('Role'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppTheme.lightGray),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: allowedRoles.asMap().entries.map((entry) {
                  final index = entry.key;
                  final role = entry.value;
                  return Column(
                    children: [
                      RadioListTile<UserRole>(
                        title: Text(
                          role.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          _roleDescription(role),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                        value: role,
                        groupValue: _selectedRole,
                        activeColor: AppTheme.primaryColor,
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedRole = v);
                        },
                      ),
                      if (index < allowedRoles.length - 1)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 32),

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _sendInvite,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Send Invite',
                        style: TextStyle(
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

  Widget _buildSuccessState(
    BuildContext context,
    AsyncValue<List<Shop>>? shopsAsync,
  ) {
    // Resolve the shop name for the success message if possible.
    String shopLabel = '';
    if (shopsAsync != null) {
      shopsAsync.whenData((shops) {
        final match = shops.cast<Shop?>().firstWhere(
          (s) => s?.id == _selectedShopId,
          orElse: () => null,
        );
        if (match != null) shopLabel = ' at ${match.name}';
      });
    }

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.mark_email_read_outlined,
            size: 80,
            color: AppTheme.successGreen,
          ),
          const SizedBox(height: 24),
          const Text(
            'Invite Sent!',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppTheme.charcoal,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${_emailController.text.trim()} will receive an email with a link to set up their account as a ${_selectedRole.displayName}$shopLabel.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              color: AppTheme.mediumGray,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 40),
          OutlinedButton(
            onPressed: () => setState(() {
              _inviteSent = false;
              _emailController.clear();
              _errorMessage = null;
            }),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: AppTheme.primaryColor),
              foregroundColor: AppTheme.primaryColor,
            ),
            child: const Text(
              'Send Another Invite',
              style: TextStyle(fontSize: 15),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done', style: TextStyle(fontSize: 15)),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppTheme.charcoal,
    ),
  );

  String _roleDescription(UserRole role) {
    switch (role) {
      case UserRole.manager:
        return 'Can manage users, view analytics, and create sessions';
      case UserRole.technician:
        return 'Can view and create diagnostic sessions';
      case UserRole.admin:
        return 'Full access to all shop settings and users';
    }
  }
}
