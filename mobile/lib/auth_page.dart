import 'package:gotrue/gotrue.dart';
import 'package:material_ui/material_ui.dart';

import 'account_session.dart';
import 'widgets.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.account});

  final AccountSession account;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

enum _AuthMode { signIn, register, recover }

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _code = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _sent = false;
  bool _busy = false;
  bool _showPassword = false;
  bool _showConfirmation = false;
  String _issue = '';
  String _notice = '';

  bool get _register => _mode == _AuthMode.register;
  bool get _recovering => _mode == _AuthMode.recover;

  Future<void> _submit() async {
    if (_busy || !widget.account.available || !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _issue = '';
      _notice = '';
    });
    final email = _email.text.trim();
    try {
      if (_sent) {
        if (_recovering) {
          await widget.account.resetPassword(email, _code.text, _password.text);
          if (mounted) {
            _changeMode(_AuthMode.signIn);
            _email.text = email;
            setState(
              () =>
                  _notice = 'Đã đặt mật khẩu. Hãy đăng nhập bằng mật khẩu mới.',
            );
          }
          return;
        }
        await widget.account.verifyCode(email, _code.text);
        return;
      }
      if (_recovering) {
        await widget.account.sendCode(email, recovery: true);
      } else if (_register) {
        if (await widget.account.register(
          email,
          _password.text,
          _name.text.trim(),
        )) {
          return;
        }
      } else {
        await widget.account.signIn(email, _password.text);
        return;
      }
      if (mounted) _showCode();
    } catch (error) {
      if (!mounted) return;
      if (_mode == _AuthMode.signIn &&
          !_sent &&
          error is AuthException &&
          error.code == 'email_not_confirmed') {
        _showCode();
        return;
      }
      setState(() {
        _issue = _sent
            ? _recovering
                  ? 'Chưa đặt lại được mật khẩu. Kiểm tra mã và mật khẩu mới hoặc gửi lại mã.'
                  : 'Không xác nhận được mã. Hãy nhập mã mới nhất trong email.'
            : switch (_mode) {
                _AuthMode.signIn =>
                  'Chưa đăng nhập được. Kiểm tra email và mật khẩu.',
                _AuthMode.register =>
                  'Chưa đăng ký được. Kiểm tra email và mật khẩu rồi thử lại.',
                _AuthMode.recover => 'Chưa gửi được mã. Hãy thử lại.',
              };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showCode() {
    _password.clear();
    _confirmation.clear();
    setState(() {
      _sent = true;
      _showPassword = false;
      _showConfirmation = false;
    });
  }

  Future<void> _resend() async {
    if (_busy || !widget.account.available) return;
    setState(() {
      _busy = true;
      _issue = '';
      _notice = '';
    });
    try {
      await widget.account.sendCode(_email.text.trim(), recovery: _recovering);
      if (mounted) {
        _code.clear();
        setState(() => _notice = 'Đã gửi mã mới. Kiểm tra hộp thư.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _issue = 'Chưa gửi được mã mới. Đợi một lát rồi thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeMode(_AuthMode mode) {
    _form.currentState!.reset();
    _name.clear();
    _email.clear();
    _password.clear();
    _confirmation.clear();
    _code.clear();
    setState(() {
      _mode = mode;
      _sent = false;
      _showPassword = false;
      _showConfirmation = false;
      _issue = '';
      _notice = '';
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    _code.dispose();
    super.dispose();
  }

  Widget _passwordField(OutlineInputBorder border, {bool confirm = false}) {
    final visible = confirm ? _showConfirmation : _showPassword;
    final newPassword = _register || _recovering;
    final next = _register && !confirm;
    return TextFormField(
      controller: confirm ? _confirmation : _password,
      readOnly: _busy,
      obscureText: !visible,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: newPassword
          ? const [AutofillHints.newPassword]
          : const [AutofillHints.password],
      textInputAction: next ? TextInputAction.next : TextInputAction.done,
      decoration: InputDecoration(
        labelText: confirm
            ? 'Nhập lại mật khẩu'
            : (_recovering ? 'Mật khẩu mới' : 'Mật khẩu'),
        hintText: newPassword && !confirm ? 'Ít nhất 8 ký tự' : null,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip:
              '${visible ? 'Ẩn' : 'Hiện'} mật khẩu${confirm ? ' nhập lại' : ''}',
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() {
            if (confirm) {
              _showConfirmation = !visible;
            } else {
              _showPassword = !visible;
            }
          }),
        ),
        border: border,
        errorMaxLines: 2,
      ),
      validator: (value) {
        final password = value ?? '';
        if (confirm) {
          return password != _password.text
              ? 'Mật khẩu nhập lại chưa khớp.'
              : null;
        }
        if (password.isEmpty) return 'Nhập mật khẩu.';
        if (newPassword && password.characters.length < 8) {
          return 'Mật khẩu cần ít nhất 8 ký tự.';
        }
        return null;
      },
      onFieldSubmitted: next ? null : (_) => _submit(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = _sent
        ? 'Nhập mã'
        : switch (_mode) {
            _AuthMode.signIn => 'Đăng nhập',
            _AuthMode.register => 'Đăng ký',
            _AuthMode.recover => 'Đặt lại mật khẩu',
          };
    final error = widget.account.available
        ? _issue
        : 'Dịch vụ đăng nhập chưa được cấu hình.';
    final notice = error.isEmpty ? _notice : error;
    final hasPassword = _recovering ? _sent : !_sent;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(3),
    );
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        shape: const Border(bottom: BorderSide(color: line)),
        backgroundColor: paper,
        foregroundColor: jadeDeep,
        scrolledUnderElevation: 0,
        title: Text('Tiếng Tranh', style: serif(22)),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                color: paper,
                border: Border(bottom: BorderSide(color: line)),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 16, 24),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: theme.textTheme.headlineMedium!.copyWith(
                                color: jadeDeep,
                                fontSize: 38,
                                height: 1.12,
                              ),
                            ),
                          ),
                        ),
                        if (!_sent && !_recovering)
                          Expanded(
                            flex: 5,
                            child: Image.asset(
                              'assets/instrument.webp',
                              height: 116,
                              excludeFromSemantics: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _sent
                              ? 'Nhập mã 6 chữ số gửi đến ${_email.text.trim()}.'
                              : switch (_mode) {
                                  _AuthMode.signIn =>
                                    'Dùng email và mật khẩu để mở thư viện.',
                                  _AuthMode.register =>
                                    'Tạo tài khoản, sau đó xác nhận email.',
                                  _AuthMode.recover =>
                                    'Nhập email để nhận mã đặt lại mật khẩu.',
                                },
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (notice.isNotEmpty) ...[
                          Semantics(
                            liveRegion: true,
                            child: Material(
                              color: error.isEmpty
                                  ? colors.primaryContainer
                                  : colors.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  notice,
                                  style: TextStyle(
                                    color: error.isEmpty
                                        ? colors.onPrimaryContainer
                                        : colors.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_register && !_sent) ...[
                          TextFormField(
                            controller: _name,
                            readOnly: _busy,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.nickname],
                            maxLength: 80,
                            decoration: InputDecoration(
                              labelText: 'Tên người dùng',
                              prefixIcon: const Icon(Icons.person_outline),
                              border: fieldBorder,
                              counterText: '',
                            ),
                            validator: (value) => (value ?? '').trim().isEmpty
                                ? 'Nhập tên người dùng.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          key: ValueKey(_sent),
                          controller: _sent ? _code : _email,
                          readOnly: _busy,
                          keyboardType: _sent
                              ? TextInputType.number
                              : TextInputType.emailAddress,
                          textInputAction: hasPassword
                              ? TextInputAction.next
                              : TextInputAction.done,
                          autofillHints: _sent
                              ? const [AutofillHints.oneTimeCode]
                              : const [AutofillHints.username],
                          maxLength: _sent ? 6 : 254,
                          decoration: InputDecoration(
                            labelText: _sent ? 'Mã xác nhận' : 'Email',
                            hintText: _sent ? null : 'ban@gmail.com',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            prefixIcon: Icon(
                              _sent ? Icons.pin_outlined : Icons.mail_outline,
                            ),
                            border: fieldBorder,
                            errorMaxLines: 2,
                            counterText: '',
                          ),
                          validator: (value) {
                            if (_sent) {
                              return RegExp(r'^\d{6}$').hasMatch(value ?? '')
                                  ? null
                                  : 'Nhập mã gồm 6 chữ số.';
                            }
                            final email = value?.trim() ?? '';
                            if (email.isEmpty) return 'Nhập email.';
                            return RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)
                                ? null
                                : 'Nhập email hợp lệ.';
                          },
                          onFieldSubmitted: hasPassword
                              ? null
                              : (_) => _submit(),
                        ),
                        if (hasPassword) ...[
                          const SizedBox(height: 14),
                          _passwordField(fieldBorder),
                          if (_register) ...[
                            const SizedBox(height: 14),
                            _passwordField(fieldBorder, confirm: true),
                          ],
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          onPressed: widget.account.available && !_busy
                              ? _submit
                              : null,
                          icon: Icon(
                            hasPassword
                                ? Icons.lock_outline
                                : Icons.mail_outline,
                          ),
                          label: Text(
                            _busy
                                ? 'Đang xử lý…'
                                : _sent
                                ? (_recovering ? 'Lưu mật khẩu' : 'Xác nhận mã')
                                : (_mode == _AuthMode.signIn
                                      ? 'Đăng nhập'
                                      : 'Gửi mã xác nhận'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Divider(height: 1, color: colors.outlineVariant),
                        const SizedBox(height: 6),
                        if (!_sent && _mode == _AuthMode.signIn)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _changeMode(_AuthMode.recover),
                            child: const Text('Đặt lại mật khẩu'),
                          ),
                        if (_sent)
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: _busy ? null : _resend,
                                child: const Text('Gửi lại mã'),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _changeMode(_mode),
                                child: const Text('Đổi email'),
                              ),
                            ],
                          )
                        else if (_recovering)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _changeMode(_AuthMode.signIn),
                            child: const Text('Quay lại đăng nhập'),
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _register
                                    ? 'Đã có tài khoản?'
                                    : 'Chưa có tài khoản?',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _changeMode(
                                        _register
                                            ? _AuthMode.signIn
                                            : _AuthMode.register,
                                      ),
                                child: Text(
                                  _register ? 'Đăng nhập' : 'Đăng ký',
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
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
