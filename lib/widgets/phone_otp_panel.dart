import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/validators.dart';

/// Reusable Phone + 6-digit OTP verification panel with country code selector
/// (defaulting to +91) and resend countdown. Used for both login and linking.
class PhoneOtpPanel extends StatefulWidget {
  final bool isLinking;
  final String submitLabel;
  final VoidCallback? onSuccess;
  final Duration resendCooldown;

  const PhoneOtpPanel({
    super.key,
    this.isLinking = false,
    this.submitLabel = 'Verify & Sign In',
    this.onSuccess,
    this.resendCooldown = const Duration(seconds: 60),
  });

  @override
  State<PhoneOtpPanel> createState() => _PhoneOtpPanelState();
}

class _PhoneOtpPanelState extends State<PhoneOtpPanel> {
  final _phoneFormKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _otpCtrl;

  String _countryCode = '+91';
  Timer? _countdownTimer;
  int _secondsRemaining = 0;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController();
    _otpCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _secondsRemaining = widget.resendCooldown.inSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  Future<void> _sendOtp({bool forceResend = false}) async {
    if (!forceResend && !_phoneFormKey.currentState!.validate()) return;
    final e164 = Validators.normalizeE164Phone(_countryCode, _phoneCtrl.text);
    if (e164 == null) return;

    final auth = context.read<AuthProvider>();
    final ok = await auth.sendPhoneOtp(
      e164Phone: e164,
      isLinking: widget.isLinking,
      forceResend: forceResend,
    );
    if (!mounted) return;
    if (ok) {
      // Auto-verification on Android may have already signed in or linked.
      if (!auth.isPhoneCodeSent) {
        widget.onSuccess?.call();
      } else {
        _startCountdown();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Failed to send verification code'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _verifyOtp() async {
    if (!_otpFormKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final code = _otpCtrl.text.trim();
    final ok = widget.isLinking
        ? await auth.linkPhoneWithOtp(code)
        : await auth.verifyPhoneOtp(code);
    if (!mounted) return;
    if (ok) {
      widget.onSuccess?.call();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'OTP verification failed'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _changeNumber() {
    _countdownTimer?.cancel();
    setState(() {
      _secondsRemaining = 0;
      _otpCtrl.clear();
    });
    context.read<AuthProvider>().resetPhoneAuthState();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final codeSent = auth.isPhoneCodeSent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!codeSent)
          Form(
            key: _phoneFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final ccField = DropdownButtonFormField<String>(
                      value: _countryCode,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Code',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      items: Validators.countryCodes
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c.code,
                              child: Text(
                                c.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: auth.isLoading
                          ? null
                          : (v) {
                              if (v != null) setState(() => _countryCode = v);
                            },
                    );

                    final phoneField = TextFormField(
                      controller: _phoneCtrl,
                      enabled: !auth.isLoading,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d\s\-()+]')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        hintText: _countryCode == '+91' ? '9876543210' : 'Mobile number',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        filled: true,
                      ),
                      validator: (v) => Validators.phoneForCountry(v, _countryCode),
                      onFieldSubmitted: (_) => _sendOtp(),
                    );

                    if (constraints.maxWidth < 310) {
                      return Column(
                        children: [
                          ccField,
                          const SizedBox(height: 12),
                          phoneField,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 120, child: ccField),
                        const SizedBox(width: 10),
                        Expanded(child: phoneField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: auth.isLoading ? null : () => _sendOtp(),
                  icon: auth.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: WareSphereColors.charcoal,
                          ),
                        )
                      : const Icon(Icons.sms_outlined),
                  label: const Text('Send OTP'),
                ),
              ],
            ),
          )
        else
          Form(
            key: _otpFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Enter 6-digit code sent to ${auth.pendingPhoneNumber ?? '$_countryCode${_phoneCtrl.text.trim()}'}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: auth.isLoading ? null : _changeNumber,
                      child: const Text('Change'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _otpCtrl,
                  enabled: !auth.isLoading,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: '6-digit OTP',
                    hintText: '••••••',
                    prefixIcon: const Icon(Icons.pin_outlined),
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    filled: true,
                  ),
                  validator: Validators.otpCode,
                  onFieldSubmitted: (_) => _verifyOtp(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      _secondsRemaining > 0
                          ? 'Resend in ${_secondsRemaining}s'
                          : "Didn't receive a code?",
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withAlpha(150),
                      ),
                    ),
                    TextButton(
                      onPressed: (auth.isLoading || _secondsRemaining > 0)
                          ? null
                          : () => _sendOtp(forceResend: true),
                      child: const Text('Resend OTP'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: auth.isLoading ? null : _verifyOtp,
                  child: auth.isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: WareSphereColors.charcoal,
                          ),
                        )
                      : Text(widget.submitLabel),
                ),
              ],
            ),
          ),
        if (kDebugMode) ...[
          const SizedBox(height: 10),
          Text(
            'Development only: use Firebase Console test phone numbers to verify without SMS.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withAlpha(130),
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
