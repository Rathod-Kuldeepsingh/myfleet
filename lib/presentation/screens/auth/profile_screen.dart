import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:signature/signature.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../services/pdf_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _companyCtrl;
  late TextEditingController _companyAddrCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _signatoryNameCtrl;
  late SignatureController _sigCtrl;
  SignatureDisplayMode _signatureMode = SignatureDisplayMode.name;
  Uint8List? _savedSignature;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    _nameCtrl = TextEditingController(text: user?.fullName ?? '');
    _companyCtrl = TextEditingController(text: user?.companyName ?? '');
    _companyAddrCtrl = TextEditingController(text: user?.companyAddress ?? '');
    _phoneCtrl = TextEditingController(text: user?.phone ?? '');
    _signatoryNameCtrl = TextEditingController();
    _sigCtrl = SignatureController(
      penStrokeWidth: 2.5,
      penColor: AppColors.primary,
      exportBackgroundColor: Colors.transparent,
    );
    _loadExistingSignature();
  }

  Future<void> _loadExistingSignature() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final config = await ref.read(pdfServiceProvider).loadSignatureConfig(user.id);
    if (mounted) {
      setState(() {
        _signatureMode = config.mode;
        _savedSignature = config.signatureBytes;
        _signatoryNameCtrl.text = config.signatoryName ?? '';
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _companyAddrCtrl.dispose();
    _phoneCtrl.dispose();
    _signatoryNameCtrl.dispose();
    _sigCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authProvider).user;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      final pdfSvc = ref.read(pdfServiceProvider);
      var modeToSave = _signatureMode;
      if (_sigCtrl.isNotEmpty) {
        final exported = await _sigCtrl.toPngBytes();
        if (exported != null && exported.isNotEmpty) {
          await pdfSvc.saveSignatureBytes(user.id, exported);
          _savedSignature = exported;
          if (modeToSave == SignatureDisplayMode.none) {
            modeToSave = SignatureDisplayMode.drawn;
          }
        }
      }
      await pdfSvc.saveSignatureConfig(
        user.id,
        mode: modeToSave,
        signatoryName: _signatoryNameCtrl.text.trim(),
      );
      await ref.read(authProvider.notifier).updateProfile(
            user.copyWith(
              fullName: _nameCtrl.text.trim(),
              companyName: _companyCtrl.text.trim(),
              companyAddress: _companyAddrCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile & signature updated.')),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('User Profile')),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          context.horizontalPadding,
          context.hp(0.025, min: 16, max: 28),
          context.horizontalPadding,
          context.hp(0.025, min: 16, max: 28) + context.keyboardInset,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.contentMaxWidth),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          (user?.fullName.isNotEmpty == true ? user!.fullName[0] : 'Q')
                              .toUpperCase(),
                        ),
                      ),
                      title: Text(
                        user?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'User ID: ${user?.id ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _companyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company / Agency Name',
                      prefixIcon: Icon(Icons.business_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _companyAddrCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Company Address (Shown on Invoice PDF)',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Authorized Signatory Configuration & Signature Pad
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Authorized Signatory (Invoice PDF)',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (_signatureMode == SignatureDisplayMode.drawn)
                                TextButton.icon(
                                  onPressed: () async {
                                    _sigCtrl.clear();
                                    if (user != null) {
                                      await ref
                                          .read(pdfServiceProvider)
                                          .clearSignature(user.id);
                                    }
                                    if (mounted) {
                                      setState(() => _savedSignature = null);
                                    }
                                  },
                                  icon: const Icon(Icons.clear_rounded, size: 16),
                                  label: const Text('Clear'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<SignatureDisplayMode>(
                            segments: const [
                              ButtonSegment(
                                value: SignatureDisplayMode.name,
                                label: Text('Name'),
                                icon: Icon(Icons.badge_outlined, size: 16),
                              ),
                              ButtonSegment(
                                value: SignatureDisplayMode.drawn,
                                label: Text('Drawn'),
                                icon: Icon(Icons.draw_outlined, size: 16),
                              ),
                              ButtonSegment(
                                value: SignatureDisplayMode.none,
                                label: Text('Nothing'),
                                icon: Icon(Icons.horizontal_rule_rounded, size: 16),
                              ),
                            ],
                            selected: {_signatureMode},
                            onSelectionChanged: (sel) {
                              setState(() => _signatureMode = sel.first);
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_signatureMode == SignatureDisplayMode.name)
                            TextFormField(
                              controller: _signatoryNameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Signatory Display Name (Optional)',
                                hintText: 'Defaults to Company / Full Name',
                                prefixIcon: Icon(Icons.verified_user_outlined),
                              ),
                            )
                          else if (_signatureMode == SignatureDisplayMode.none)
                            Text(
                              'Leaves a clean blank line above "Authorized Signatory" for manual signing or stamp.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            )
                          else ...[
                            if (_savedSignature != null) ...[
                              Text(
                                'Saved signature preview:',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: 64,
                                width: double.infinity,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Image.memory(
                                  _savedSignature!,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Text(
                              'Draw below to set or update signature:',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 130,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Signature(
                                  controller: _sigCtrl,
                                  backgroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save Profile'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
