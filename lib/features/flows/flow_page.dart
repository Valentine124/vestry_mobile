import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_state.dart';
import '../../core/models/parish_role.dart';
import '../../core/money.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../finance/financial_providers.dart';
import '../finance/financial_records.dart';
import '../parish/parish_providers.dart';
import '../../theme/vestry_theme.dart';

class FlowPage extends ConsumerStatefulWidget {
  const FlowPage({
    required this.title,
    this.resultDate,
    this.resultFormat,
    this.resultType,
    super.key,
  });
  final String title;
  final DateTime? resultDate;
  final String? resultFormat;
  final String? resultType;

  @override
  ConsumerState<FlowPage> createState() => _FlowPageState();
}

class _FlowPageState extends ConsumerState<FlowPage> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final List<_ExpenseDraft> _expenseDrafts = [_ExpenseDraft()];
  String _category = 'Plate offering';
  static const _newCategoryValue = '__add_custom_category__';
  String _actingRole = 'Chairman';
  String _decision = 'Approve';
  String _correctionType = 'Reversal';
  String _format = 'PDF';
  String _inviteRole = 'Minister';
  bool _busy = false;
  bool _profileLoading = false;
  String? _formMessage;
  Map<String, String> _initialProfile = const {};
  DateTime _date = DateTime.now();
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    final lagosNow = DateTime.now().toUtc().add(const Duration(hours: 1));
    _date =
        widget.resultDate ??
        DateTime(lagosNow.year, lagosNow.month, lagosNow.day);
    _fromDate = DateTime(lagosNow.year, lagosNow.month, 1);
    _toDate = DateTime(lagosNow.year, lagosNow.month, lagosNow.day);
    _format = widget.resultFormat ?? _format;
    if (_isProfileEdit) {
      _profileLoading = true;
      unawaited(_loadProfileForEdit());
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final draft in _expenseDrafts) {
      draft.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String key) =>
      _controllers.putIfAbsent(key, TextEditingController.new);

  Future<void> _loadProfileForEdit() async {
    try {
      final profile = ParishProfile.fromJson(
        await ref.read(vestryApiProvider).parishProfile(),
      );
      _initialProfile = {
        'Parish name': profile.name,
        'Synod': profile.synodName ?? '',
        'Presbytery': profile.presbyteryName ?? '',
        'Congregation / Preaching Point': profile.congregationName ?? '',
      };
      for (final entry in _initialProfile.entries) {
        _controller(entry.key).text = entry.value;
      }
    } on ApiException catch (error) {
      _formMessage = error.message;
    } on FormatException catch (error) {
      _formMessage = error.message;
    } finally {
      if (mounted) setState(() => _profileLoading = false);
    }
  }

  ParishRole get _role => ref.watch(activeRoleProvider) ?? ParishRole.viewer;
  // The API validates parish court details when generating a return. The
  // current profile response schema does not include enough fields to safely
  // make a client-side prerequisite decision.
  bool get _courtPrerequisitesComplete => true;

  @override
  Widget build(BuildContext context) {
    final description = _description;
    final isDenied = !_allowedForRole;
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text(widget.title)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              widget.title,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              description,
              style: const TextStyle(
                color: VestryColors.muted,
                height: 1.45,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 17),
            if (isDenied) ...[
              const _Notice(
                text: 'This role does not have permission to perform this action. The action is hidden in the live app for unauthorized roles.',
                error: true,
              ),
            ] else ...[
              if (_isApproval) _approvalContext(),
              if (_isPayment) _paymentContext(),
              if (_isDeletion) _deletionContext(),
              if (_isReport) _reportPreview(),
              if (_isOfficers) _officersContent(),
              if (_isInvitations) _invitationsContent(),
              if (_isTransfer) _transferContent(),
              if (_isProfile) _profileContent(),
              if (_isLogo) _logoContent(),
              if (_isAccount) _accountContent(),
              if (_isTransactionDetails) _detailContent(),
              if (_isDownloadResult) _downloadResultContent(),
              if (_hasForm) _formContent(),
              if (_hasPrimaryAction) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed:
                        _busy ||
                            _contractBlocked ||
                            _profileLoading ||
                            (_isProfileEdit && _initialProfile.isEmpty) ||
                            (_isCourtReturn && !_courtPrerequisitesComplete)
                        ? null
                        : _submit,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _isReport || _isCourtReturn
                                ? Icons.file_download_outlined
                                : Icons.check_rounded,
                          ),
                    label: Text(_primaryAction),
                  ),
                ),
              ],
              const SizedBox(height: 17),
              const _Notice(
                text: 'The server enforces parish permissions and remains the source of truth for every financial action.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool get _isIncomeEntry => widget.title == 'Record income';
  bool get _isExpenseEntry => widget.title == 'Record expense';
  bool get _isCorrection => widget.title == 'Correct income';
  bool get _isApproval =>
      widget.title == 'Approve or reject expense' ||
      widget.title == 'Pending approvals';
  bool get _isPayment => widget.title == 'Mark expense paid';
  bool get _isDeletion => widget.title == 'Delete expense';
  bool get _isCourtReturn =>
      widget.title.startsWith('D1') ||
      widget.title.startsWith('D2') ||
      widget.title == 'Court returns';
  bool get _isReport =>
      widget.title.contains('report') || widget.title.contains('journal');
  bool get _isOfficers => widget.title.contains('Officers');
  bool get _isInvitations => widget.title.contains('Invitations');
  bool get _isTransfer => widget.title.contains('Transfer role');
  bool get _isProfile => widget.title.toLowerCase().contains('parish profile');
  bool get _isProfileEdit => widget.title == 'Edit parish profile';
  bool get _isLogo => widget.title.contains('logo');
  bool get _isAccount => widget.title.contains('Account & security');
  bool get _isIncomeDetails => widget.title == 'Income entry details';
  bool get _isIncomeCorrectionDetails =>
      widget.title == 'Income correction details';
  bool get _isTransactionDetails =>
      _isIncomeDetails || _isIncomeCorrectionDetails;
  bool get _isDownloadResult => widget.title == 'Court return download result';
  bool get _isAuthForm => widget.title == 'Create invitation';
  bool get _hasForm =>
      _isIncomeEntry ||
      _isExpenseEntry ||
      _isCorrection ||
      _isAuthForm ||
      _isProfileEdit ||
      _isAccount ||
      _isCourtReturn;
  bool get _hasPrimaryAction =>
      !_isOfficers &&
      !_isInvitations &&
      !_isLogo &&
      !_isReport &&
      !_isTransactionDetails &&
      !_isDownloadResult &&
      !_isTransfer &&
      widget.title != 'Parish profile';

  bool get _contractBlocked =>
      _isCorrection || _isApproval || _isPayment || _isDeletion;

  bool get _allowedForRole {
    if (_isIncomeEntry ||
        _isExpenseEntry ||
        _isCorrection ||
        _isPayment ||
        _isDeletion) {
      return _role == ParishRole.treasurer;
    }
    if (_isApproval) {
      return _role == ParishRole.chairman || _role == ParishRole.minister;
    }
    if (_isAuthForm || _isTransfer || _isLogo || _isProfileEdit) {
      return _role == ParishRole.chairman;
    }
    return true;
  }

  String get _primaryAction {
    if (_isIncomeEntry) return 'Save income';
    if (_isExpenseEntry) return 'Submit for approval';
    if (_isCorrection) return 'Review correction';
    if (_isApproval) return _decision;
    if (_isPayment) return 'Confirm paid';
    if (_isDeletion) return 'Delete expense';
    if (_isAuthForm) return 'Create invitation';
    if (_isTransfer) return 'Review transfer';
    if (_isProfileEdit) return 'Save parish profile';
    if (_isCourtReturn) return 'Generate ${_format.toLowerCase()}';
    if (_isAccount) return 'Save security settings';
    if (_isTransactionDetails) {
      return _isIncomeDetails ? 'Correct income' : 'Delete expense';
    }
    return 'Continue';
  }

  String get _confirmationText {
    if (_isApproval) {
      final actingRole = _role == ParishRole.minister
          ? 'Minister'
          : _actingRole;
      return 'Submit $_decision as $actingRole? This decision cannot be changed.';
    }
    if (_isExpenseEntry) {
      final total = Money(
        _expenseDrafts.fold<int>(
          0,
          (sum, draft) => sum + Money.parse(draft.amount.text).kobo,
        ),
      );
      return 'Submit ${_expenseDrafts.length} ${_expenseDrafts.length == 1 ? 'expense' : 'expenses'} totalling ${total.formatted} for approval by the Chairman and Minister?';
    }
    if (_isPayment) {
      return 'Mark the ₦240,000.00 sound equipment expense for Tunde Bello as paid? Both approval roles have approved it.';
    }
    if (_isDeletion) {
      return 'Delete the pending ₦76,000.00 choir robe expense? This cannot be undone.';
    }
    if (_isAuthForm) {
      return 'Create a $_inviteRole invitation for ${_controller('Email address').text}? It expires in 7 days and can be accepted once.';
    }
    if (_isCorrection) {
      return 'Save this permanent correction linked to the original income entry?';
    }
    return 'Continue with this action?';
  }

  String get _description {
    if (_isIncomeEntry) {
      return 'Record a positive parish receipt. Amounts are entered in NGN and saved to two decimal places.';
    }
    if (_isExpenseEntry) {
      return 'Submit this expense request for approval by both the Chairman and Minister.';
    }
    if (_isCorrection) {
      return 'Corrections are permanent records linked to the original income entry.';
    }
    if (_isApproval) {
      return 'This decision is recorded once for the selected role and cannot be changed through this workflow.';
    }
    if (_isPayment) {
      return 'Only expenses approved by both Chairman and Minister can be marked paid.';
    }
    if (_isDeletion) {
      return 'Deletion is available only while the expense is pending and neither approver has acted.';
    }
    if (_isCourtReturn) {
      return 'Choose a Sunday collection date. The court details and officer assignments must be complete to generate a return.';
    }
    if (_isReport) {
      return 'All roles can view this report. Dates use the selected Africa/Lagos calendar period.';
    }
    if (_isAuthForm) {
      return 'Invite a Minister or Treasurer. The invitation expires after 7 days and can be accepted once.';
    }
    if (_isTransfer) {
      return 'Current role holders are available below. Role transfers remain blocked until the backend provides a way to find eligible parish accounts.';
    }
    if (_isProfile) {
      return 'Synod, Presbytery and Congregation / Preaching Point are required for court returns.';
    }
    if (_isLogo) {
      return 'Upload a PNG, JPEG or WebP parish logo up to 5 MB.';
    }
    if (_isOfficers) {
      return 'All parish roles can view current role holders and assignment details.';
    }
    if (_isInvitations) {
      return 'Review pending, accepted, revoked and expired invitations.';
    }
    if (_isAccount) {
      return 'Change the password for the signed-in account. The backend restarts this session with a refreshed cookie.';
    }
    if (_isTransactionDetails) {
      return 'Transaction details, including permanent correction or approval context.';
    }
    if (_isDownloadResult) return 'Your court return is ready for review.';
    return 'View parish information and reporting options.';
  }

  Widget _formContent() {
    final fields = _formFields;
    final session = ref.watch(appSessionProvider).asData?.value;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_profileLoading) const LinearProgressIndicator(),
          if (_formMessage != null) ...[
            _Notice(text: _formMessage!, error: true),
            const SizedBox(height: 12),
          ],
          if (_isAuthForm) ...[
            _dropdown<String>(
              label: 'Role to invite',
              value: _inviteRole,
              values: const ['Minister', 'Treasurer'],
              onChanged: (value) => setState(() => _inviteRole = value!),
            ),
            const SizedBox(height: 12),
          ],
          if (_isApproval) ...[
            _dropdown<String>(
              label: 'Acting role',
              value: _role == ParishRole.minister ? 'Minister' : _actingRole,
              values: const ['Chairman', 'Minister'],
              onChanged: (value) => setState(() => _actingRole = value!),
            ),
            const SizedBox(height: 12),
            _dropdown<String>(
              label: 'Decision',
              value: _decision,
              values: const ['Approve', 'Reject'],
              onChanged: (value) => setState(() => _decision = value!),
            ),
          ],
          if (_isCorrection) ...[
            _dropdown<String>(
              label: 'Correction type',
              value: _correctionType,
              values: const ['Reversal', 'Adjustment'],
              onChanged: (value) => setState(() => _correctionType = value!),
            ),
            const SizedBox(height: 9),
            const _Notice(
              text: 'A reversal must be negative. An adjustment may be positive or negative but cannot be zero or exceed the remaining original balance.',
            ),
          ],
          if (_isIncomeEntry) ...[
            _dateField(label: 'Income date'),
            const SizedBox(height: 12),
            _incomeCategoryField(),
            const SizedBox(height: 12),
            if (_category == _newCategoryValue)
              TextFormField(
                controller: _controller('Custom category'),
                decoration: const InputDecoration(
                  labelText: 'New custom category',
                ),
                validator: (value) =>
                    _category == _newCategoryValue &&
                        (value == null || value.trim().isEmpty)
                    ? 'Enter a category name.'
                    : null,
              ),
            const SizedBox(height: 12),
          ],
          if (_isExpenseEntry) _expenseBatchForm(),
          for (final field in fields) ...[
            if (field.date)
              _dateField(label: field.label)
            else
              _textField(field),
            const SizedBox(height: 12),
          ],
          if (_isExpenseEntry)
            const _Notice(
              text: 'Both Chairman and Minister must approve before the Treasurer can mark this expense paid.',
            ),
          if (_isCourtReturn) ...[
            _dateField(label: 'Sunday collection date', sundayOnly: true),
            const SizedBox(height: 12),
            Text(
              'ISO week ${_weekNumber(_date)}',
              style: const TextStyle(
                color: VestryColors.forest,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            _dropdown<String>(
              label: 'File format',
              value: _format,
              values: const ['PDF', 'Word (.docx)'],
              onChanged: (value) => setState(() => _format = value!),
            ),
            const SizedBox(height: 12),
            if (widget.title.startsWith('D1'))
              const _Notice(
                text: 'D1 uses the seven standard income categories. Custom categories are excluded. Financial Secretary name is optional.',
              ),
            if (widget.title.startsWith('D2'))
              const _Notice(
                text: 'D2 sections: General Assembly 15%, Synod 9%, Presbytery 6%, calculated from the selected standard-category total. Cash, cheque and receipt fields stay blank for manual completion.',
              ),
            if (widget.title.startsWith('D1') || widget.title.startsWith('D2'))
              const SizedBox(height: 10),
            _Notice(
              text: 'The server checks parish court details and current role assignments when generating this return.',
            ),
            if (!_courtPrerequisitesComplete &&
                _role == ParishRole.chairman) ...[
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/flow', extra: 'Edit parish profile'),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Complete parish profile'),
                ),
              ),
            ],
          ],
          if (_isAccount) ...[
            const SizedBox(height: 4),
            Text(
              session?.user?.name ?? '',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(
              '${session?.parish?.name ?? ''} · ${_role.label}',
              style: TextStyle(color: VestryColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            const _Notice(
              text: 'Passwords must be 12 to 128 characters. OAuth-only accounts may leave the current password blank when setting a password for the first time.',
            ),
          ],
        ],
      ),
    );
  }

  List<_FieldSpec> get _formFields {
    if (_isIncomeEntry) {
      return const [
        _FieldSpec('Description', hint: 'e.g. Sunday service collection'),
        _FieldSpec('Amount', numeric: true, hint: '0.00'),
      ];
    }
    if (_isCorrection) {
      return const [
        _FieldSpec('Correction date', date: true),
        _FieldSpec('Description', hint: 'Reason for the correction'),
        _FieldSpec(
          'Signed amount',
          numeric: true,
          signed: true,
          hint: 'e.g. -2500.00',
        ),
      ];
    }
    if (_isAuthForm) {
      return const [_FieldSpec('Email address', hint: 'name@example.com')];
    }
    if (_isProfileEdit) {
      return const [
        _FieldSpec('Parish name'),
        _FieldSpec('Synod'),
        _FieldSpec('Presbytery'),
        _FieldSpec('Congregation / Preaching Point'),
      ];
    }
    if (_isCourtReturn) {
      return const [_FieldSpec('Financial Secretary (optional)')];
    }
    if (_isAccount) {
      return [
        const _FieldSpec('Current password (if set)', secret: true),
        const _FieldSpec('New password (12–128 characters)', secret: true),
        const _FieldSpec('Confirm new password', secret: true),
      ];
    }
    return const [];
  }

  Widget _textField(_FieldSpec field) => TextFormField(
    controller: _controller(field.label),
    keyboardType: field.numeric
        ? const TextInputType.numberWithOptions(decimal: true, signed: true)
        : TextInputType.text,
    obscureText: field.secret,
    decoration: InputDecoration(labelText: field.label, hintText: field.hint),
    validator: (value) {
      if (field.label == 'Financial Secretary (optional)') return null;
      if (_isAccount && field.label == 'Current password (if set)') return null;
      if (_isProfileEdit && field.label != 'Parish name') return null;
      if (value == null || value.trim().isEmpty) {
        return 'This field is required.';
      }
      if (field.numeric && !_validAmount(value, signed: field.signed)) {
        return 'Enter a valid amount with up to two decimal places.';
      }
      if (field.label == 'Email address' && !value.contains('@')) {
        return 'Enter a valid email address.';
      }
      if (field.secret && (value.length < 12 || value.length > 128)) {
        return 'Use 12–128 characters.';
      }
      return null;
    },
  );

  bool _validAmount(String value, {bool signed = false}) {
    final normalized = value.trim();
    final pattern = signed ? r'^-?\d+(\.\d{1,2})?$' : r'^\d+(\.\d{1,2})?$';
    if (!RegExp(pattern).hasMatch(normalized)) return false;
    return normalized
        .replaceAll(RegExp(r'[^0-9]'), '')
        .contains(RegExp('[1-9]'));
  }

  Widget _dateField({required String label, bool sundayOnly = false}) => Card(
    child: ListTile(
      leading: const Icon(
        Icons.calendar_month_outlined,
        color: VestryColors.forest,
      ),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: VestryColors.muted),
      ),
      subtitle: Text(
        '${_date.day.toString().padLeft(2, '0')} ${_month(_date.month)} ${_date.year}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: () async {
        final value = await showDatePicker(
          context: context,
          initialDate: _date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
          selectableDayPredicate: sundayOnly
              ? (date) => date.weekday == DateTime.sunday
              : null,
        );
        if (value != null) setState(() => _date = value);
      },
    ),
  );

  Widget _rangeDateField({
    required String label,
    required DateTime value,
    required ValueChanged<DateTime> onChanged,
  }) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      title: Text(
        label,
        style: const TextStyle(fontSize: 11, color: VestryColors.muted),
      ),
      subtitle: Text(
        '${value.day.toString().padLeft(2, '0')} ${_month(value.month)} ${value.year}',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(Icons.calendar_month_outlined, size: 18),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) onChanged(picked);
      },
    ),
  );

  Widget _incomeCategoryField() => ref
      .watch(incomeCategoryOptionsProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, stack) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _incomeCategoryDropdown(
              standardIncomeCategories
                  .map(
                    (label) =>
                        IncomeCategoryOption(label: label, isStandard: true),
                  )
                  .toList(growable: false),
            ),
            const SizedBox(height: 6),
            const Text(
              'Custom categories could not be loaded. Standard categories are available.',
              style: TextStyle(color: VestryColors.muted, fontSize: 11),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => ref.invalidate(incomeCategoryOptionsProvider),
                child: const Text('Retry categories'),
              ),
            ),
          ],
        ),
        data: (options) => _incomeCategoryDropdown(options.items),
      );

  Widget _incomeCategoryDropdown(List<IncomeCategoryOption> options) {
    final labels = options.map((item) => item.label).toSet().toList();
    final values = [...labels, _newCategoryValue];
    final selected = values.contains(_category)
        ? _category
        : (labels.isEmpty ? _newCategoryValue : labels.first);
    return DropdownButtonFormField<String>(
      initialValue: selected,
      decoration: const InputDecoration(labelText: 'Category'),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option.label, child: Text(option.label)),
        const DropdownMenuItem(
          value: _newCategoryValue,
          child: Text('Add a custom category'),
        ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _category = value);
      },
    );
  }

  Widget _expenseBatchForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var index = 0; index < _expenseDrafts.length; index++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Expense ${index + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (_expenseDrafts.length > 1)
                      IconButton(
                        tooltip: 'Remove expense',
                        onPressed: () {
                          setState(() {
                            _expenseDrafts.removeAt(index).dispose();
                          });
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
                _expenseDateField(_expenseDrafts[index]),
                const SizedBox(height: 8),
                _expenseTextField(
                  _expenseDrafts[index].category,
                  'Category',
                  hint: 'e.g. Utilities',
                ),
                const SizedBox(height: 10),
                _expenseTextField(
                  _expenseDrafts[index].description,
                  'Description',
                  hint: 'What is this expense for?',
                ),
                const SizedBox(height: 10),
                _expenseTextField(
                  _expenseDrafts[index].payee,
                  'Payee',
                  hint: 'Person or business',
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _expenseDrafts[index].amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount (NGN)',
                    hintText: '0.00',
                  ),
                  validator: (value) => value == null || !_validAmount(value)
                      ? 'Enter a positive amount with up to two decimal places.'
                      : null,
                ),
              ],
            ),
          ),
        ),
      if (_expenseDrafts.length < 100)
        OutlinedButton.icon(
          onPressed: () =>
              setState(() => _expenseDrafts.add(_ExpenseDraft(date: _date))),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add another expense'),
        ),
      const SizedBox(height: 8),
      const _Notice(
        text: 'The Treasurer submits the entire batch together. Both the Chairman and Minister must approve before payment.',
      ),
    ],
  );

  Widget _expenseDateField(_ExpenseDraft draft) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.calendar_month_outlined),
    title: const Text('Expense date', style: TextStyle(fontSize: 12)),
    subtitle: Text(
      '${draft.date.day.toString().padLeft(2, '0')} ${_month(draft.date.month)} ${draft.date.year}',
    ),
    trailing: const Icon(Icons.edit_calendar_outlined),
    onTap: () async {
      final date = await showDatePicker(
        context: context,
        initialDate: draft.date,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
      );
      if (date != null) setState(() => draft.date = date);
    },
  );

  Widget _expenseTextField(
    TextEditingController controller,
    String label, {
    required String hint,
  }) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label, hintText: hint),
    validator: (value) => value == null || value.trim().isEmpty
        ? 'This field is required.'
        : null,
  );

  Widget _dropdown<T>({
    required String label,
    required T value,
    required List<T> values,
    required ValueChanged<T?> onChanged,
  }) => DropdownButtonFormField<T>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: values
        .map(
          (item) => DropdownMenuItem(value: item, child: Text(item.toString())),
        )
        .toList(),
    onChanged: onChanged,
  );

  Widget _approvalContext() => const _Notice(
    text: 'Open a real batch from the expense list to see its approver roles, decisions, and timestamps. The list and batch detail response fields are not in the handoff.',
    error: true,
  );

  Widget _paymentContext() => const _Notice(
    text: 'Choose a real fully approved expense batch first. Payment must confirm its item count and exact total.',
    error: true,
  );

  Widget _reportPreview() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Inclusive date range',
        style: TextStyle(color: VestryColors.muted, fontSize: 11),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: _rangeDateField(
              label: 'From',
              value: _fromDate,
              onChanged: (date) => setState(() => _fromDate = date),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _rangeDateField(
              label: 'To',
              value: _toDate,
              onChanged: (date) => setState(() => _toDate = date),
            ),
          ),
        ],
      ),
      const SizedBox(height: 15),
      _reportDataCard(),
      const SizedBox(height: 15),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _downloadReport,
          icon: const Icon(Icons.ios_share_rounded),
          label: const Text('Download / share PDF'),
        ),
      ),
    ],
  );

  Widget _reportDataCard() {
    if (widget.title.toLowerCase().contains('journal')) {
      final period = ReportPeriod(from: _fromDate, to: _toDate);
      final journal = ref.watch(journalReportProvider(period));
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: journal.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Text(
              error is ApiException
                  ? error.message
                  : 'Could not load the journal preview.',
            ),
            data: (preview) => SelectableText(
              const JsonEncoder.withIndent('  ').convert(preview),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ),
      );
    }
    final period = ReportPeriod(from: _fromDate, to: _toDate);
    final report = ref.watch(incomeExpenditureSummaryProvider(period));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: report.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Text(
            error is ApiException
                ? error.message
                : 'Could not load the report.',
          ),
          data: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_month(_fromDate.month)} ${_fromDate.year} · Africa/Lagos',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              const Text(
                'Income by category',
                style: TextStyle(color: VestryColors.muted, fontSize: 11),
              ),
              for (final category in summary.incomeCategories)
                _ReportLine(
                  label: category.name,
                  amount: category.amount.formatted,
                ),
              _ReportLine(
                label: 'Total income',
                amount: summary.income.formatted,
                strong: true,
              ),
              const SizedBox(height: 12),
              const Text(
                'Paid expenditure by category',
                style: TextStyle(color: VestryColors.muted, fontSize: 11),
              ),
              for (final category in summary.expenditureCategories)
                _ReportLine(
                  label: category.name,
                  amount: category.amount.formatted,
                ),
              _ReportLine(
                label: 'Total paid expenditure',
                amount: summary.expenditure.formatted,
                strong: true,
              ),
              const Divider(height: 22),
              _ReportLine(
                label: summary.surplusOrDeficit.kobo < 0
                    ? 'Deficit'
                    : 'Surplus',
                amount: summary.surplusOrDeficit.formatted,
                strong: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _officersContent() {
    final holders = ref.watch(parishRoleHoldersProvider);
    return holders.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Column(
        children: [
          _Notice(
            text: error is ApiException
                ? error.message
                : 'Could not load parish role holders.',
            error: true,
          ),
          TextButton(
            onPressed: () => ref.invalidate(parishRoleHoldersProvider),
            child: const Text('Retry'),
          ),
        ],
      ),
      data: (items) => items.isEmpty
          ? const _Notice(text: 'No current role assignments were returned.')
          : Column(
              children: [
                for (final holder in items)
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.badge_outlined,
                        color: VestryColors.forest,
                      ),
                      title: Text(holder.name),
                      subtitle: Text(
                        '${holder.role} · ${holder.email}\nAssigned ${_lagosDate(holder.assignedAt)}',
                      ),
                      isThreeLine: true,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _invitationsContent() {
    final invitations = ref.watch(invitationsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        invitations.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (error, stack) => Column(
            children: [
              _Notice(
                text: error is ApiException
                    ? error.message
                    : 'Could not load invitations.',
                error: true,
              ),
              TextButton(
                onPressed: () => ref.invalidate(invitationsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? const _Notice(text: 'There are no invitations yet.')
              : Column(
                  children: [
                    for (final invitation in items)
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.mail_outline_rounded,
                            color: VestryColors.forest,
                          ),
                          title: Text(invitation.email),
                          subtitle: Text(
                            '${invitation.role} · Expires ${_lagosDate(invitation.expiresAt)}',
                          ),
                          trailing: Text(
                            invitation.status,
                            style: const TextStyle(
                              fontSize: 10,
                              color: VestryColors.muted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        if (_role == ParishRole.chairman) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () =>
                  context.push('/flow', extra: 'Create invitation'),
              icon: const Icon(Icons.mail_outline_rounded),
              label: const Text('Create invitation'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _transferContent() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Notice(
        text: 'Role transfer is blocked because there is no endpoint to discover eligible parish accounts. The app will not ask for an opaque user ID or guess a lookup route. Coordinate a member-directory endpoint with the backend team.',
        error: true,
      ),
      const SizedBox(height: 12),
      _officersContent(),
    ],
  );
  Widget _profileContent() {
    final profile = ref.watch(parishProfileProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        profile.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (error, stack) => Column(
            children: [
              _Notice(
                text: error is ApiException
                    ? error.message
                    : 'Could not load the parish profile.',
                error: true,
              ),
              TextButton(
                onPressed: () => ref.invalidate(parishProfileProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (parish) => _SummaryCard(
            title: parish.name,
            details:
                'Currency · ${parish.currencyCode}\nSynod · ${parish.synodName ?? 'Not set'}\nPresbytery · ${parish.presbyteryName ?? 'Not set'}\nCongregation / Preaching Point · ${parish.congregationName ?? 'Not set'}',
            amount: '',
          ),
        ),
        const SizedBox(height: 12),
        const _Notice(
          text: 'Court returns require Synod, Presbytery, and Congregation / Preaching Point details plus the current role holders.',
        ),
        if (_role == ParishRole.chairman) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  context.push('/flow', extra: 'Edit parish profile'),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit parish profile'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _downloadResultContent() => const _Notice(
    text: 'Generated file bytes are shared directly after a successful API download.',
  );
  Widget _logoContent() {
    final logoUrl = ref.watch(appSessionProvider).asData?.value.parish?.logoUrl;
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 150,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VestryColors.line),
          ),
          child: logoUrl == null || logoUrl.isEmpty
              ? const Icon(
                  Icons.church_outlined,
                  size: 42,
                  color: VestryColors.forest,
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.network(
                    logoUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stack) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
        ),
        const SizedBox(height: 11),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: _busy ? null : _pickAndUploadLogo,
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Choose PNG, JPEG or WebP'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy || logoUrl == null || logoUrl.isEmpty
                ? null
                : _removeLogo,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Remove current logo'),
          ),
        ),
      ],
    );
  }

  Future<void> _pickAndUploadLogo() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (image == null || !mounted) return;
      final extension = image.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        _ => null,
      };
      if (contentType == null) {
        _showResult('Choose a PNG, JPEG or WebP image.');
        return;
      }
      final bytes = await image.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        _showResult('The parish logo must be 5 MB or smaller.');
        return;
      }
      setState(() => _busy = true);
      await ref
          .read(vestryApiProvider)
          .uploadParishLogo(bytes: bytes, contentType: contentType);
      ref.invalidate(appSessionProvider);
      ref.invalidate(parishProfileProvider);
      if (mounted) _showResult('Parish logo uploaded.');
    } on ApiException catch (error) {
      if (mounted) _showResult(error.message);
    } catch (error) {
      if (mounted) _showResult('Could not upload the image: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeLogo() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove parish logo?'),
        content: const Text('This removes the current parish logo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(vestryApiProvider).deleteParishLogo();
      ref.invalidate(appSessionProvider);
      ref.invalidate(parishProfileProvider);
      if (mounted) _showResult('Parish logo removed.');
    } on ApiException catch (error) {
      if (mounted) _showResult(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _accountContent() => const SizedBox.shrink();

  Widget _detailContent() => const _Notice(
    text: 'Select a live transaction from the connected list to view its details. The list and detail response shapes are still needed from the backend.',
    error: true,
  );
  Widget _deletionContext() => const _Notice(
    text: 'Select a live pending expense or batch before deleting. This action stays disabled until its server ID and status are available.',
    error: true,
  );
  Future<void> _submit() async {
    if (_hasForm && _formKey.currentState?.validate() == false) return;
    if (_isCorrection &&
        _correctionType == 'Reversal' &&
        !_controller('Signed amount').text.trim().startsWith('-')) {
      _showResult('A reversal amount must be negative.');
      return;
    }
    if (_isAccount &&
        _controller('New password (12–128 characters)').text !=
            _controller('Confirm new password').text) {
      _showResult('New passwords do not match.');
      return;
    }
    if (_isCourtReturn && _date.weekday != DateTime.sunday) {
      _showResult('Select a Sunday collection date.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm ${_primaryAction.toLowerCase()}?'),
        content: Text(_confirmationText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final api = ref.read(vestryApiProvider);
      if (_isProfileEdit) {
        const fieldMap = {
          'Parish name': 'name',
          'Synod': 'synodName',
          'Presbytery': 'presbyteryName',
          'Congregation / Preaching Point': 'congregationName',
        };
        final changes = <String, Object?>{};
        for (final field in fieldMap.entries) {
          final value = _controller(field.key).text.trim();
          if (_initialProfile[field.key] != value) {
            changes[field.value] = value.isEmpty ? null : value;
          }
        }
        if (changes.isEmpty) {
          _showResult('No profile changes to save.');
          context.pop();
          return;
        }
        await api.updateParishProfile(changes);
        ref.invalidate(parishProfileProvider);
        ref.invalidate(appSessionProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Parish profile updated.')),
          );
          context.pop();
        }
        return;
      }
      if (_isAuthForm) {
        await api.createInvitation({
          'email': _controller('Email address').text.trim(),
          'role': _inviteRole.toUpperCase(),
        });
        ref.invalidate(invitationsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invitation created and sent by email.'),
            ),
          );
          context.pop();
        }
        return;
      }
      if (_isAccount) {
        await api.changePassword({
          if (_controller('Current password (if set)').text.isNotEmpty)
            'currentPassword': _controller('Current password (if set)').text,
          'newPassword': _controller('New password (12–128 characters)').text,
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Password changed.')));
          context.pop();
        }
        return;
      }
      if (_isIncomeEntry) {
        final category = _category == _newCategoryValue
            ? _controller('Custom category').text.trim()
            : _category;
        await api.createIncome({
          'occurredAt': _dateOnly(_date),
          'category': category,
          'description': _controller('Description').text.trim(),
          'amount': Money.parse(_controller('Amount').text).decimalString,
        });
        ref.invalidate(incomeExpenditureSummaryProvider);
        ref.invalidate(journalReportProvider);
        if (mounted) {
          _showResult('Income recorded.');
          context.pop();
        }
        return;
      }
      if (_isExpenseEntry) {
        await api.createExpenseBatch(
          _expenseDrafts
              .map(
                (draft) => <String, Object?>{
                  'expenseDate': _dateOnly(draft.date),
                  'category': draft.category.text.trim(),
                  'description': draft.description.text.trim(),
                  'payee': draft.payee.text.trim(),
                  'amount': Money.parse(draft.amount.text).decimalString,
                },
              )
              .toList(growable: false),
        );
        ref.invalidate(expenseBatchesProvider);
        if (mounted) {
          _showResult('Expense submitted for approval.');
          context.pop();
        }
        return;
      }
      if (_isCourtReturn) {
        final download = await api.courtReturn(
          d1: widget.title.startsWith('D1'),
          format: _format,
          sunday: _dateOnly(_date),
          financialSecretaryName: _controller('Financial Secretary (optional)')
              .text,
        );
        final extension = _format.toLowerCase().contains('docx')
            ? 'docx'
            : 'pdf';
        await _shareDownload(
          download,
          expectedContentType: extension == 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        );
        if (mounted) {
          _showResult('Court return downloaded and opened in the share sheet.');
        }
        return;
      }
      if (_isReport) {
        await _downloadReport();
        return;
      }
      _showResult(_unsupportedActionMessage);
    } on ApiException catch (error) {
      if (mounted) _showResult(error.message);
    } on FormatException catch (error) {
      if (mounted) _showResult(error.message);
    } catch (error) {
      if (mounted) _showResult('Could not complete the request: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showResult(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  String get _unsupportedActionMessage {
    if (_isCorrection) {
      return 'Income correction needs the original income entry ID and the backend correction request schema.';
    }
    if (_isApproval || _isPayment || _isDeletion) {
      return 'Select a real expense batch first. The backend batch ID is required for this action.';
    }
    if (_isProfileEdit) {
      return 'Parish profile update fields and success response are not defined in the handoff.';
    }
    if (_isAccount) {
      return 'Password-change fields are not defined in the handoff.';
    }
    if (_isAuthForm) {
      return 'Invitation creation fields are not defined in the handoff.';
    }
    if (_isTransfer) {
      return 'Role transfer is blocked until the backend provides eligible parish account discovery.';
    }
    return 'This action requires backend contract details that are not in the handoff.';
  }

  Future<void> _downloadReport() async {
    if (_fromDate.isAfter(_toDate)) {
      _showResult('The From date must be on or before the To date.');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final api = ref.read(vestryApiProvider);
      final from = _dateOnly(_fromDate);
      final to = _dateOnly(_toDate);
      final journal = widget.title.toLowerCase().contains('journal');
      final download = journal
          ? await api.journalPdf(from: from, to: to)
          : await api.incomeExpenditurePdf(from: from, to: to);
      await _shareDownload(download, expectedContentType: 'application/pdf');
      if (mounted) _showResult('Report opened in the share sheet.');
    } on ApiException catch (error) {
      if (mounted) _showResult(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareDownload(
    ApiDownload download, {
    required String expectedContentType,
  }) async {
    if (download.contentType != expectedContentType) {
      throw FormatException(
        'The server returned ${download.contentType} for ${download.fileName}; expected $expectedContentType.',
      );
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(download.bytes, mimeType: download.contentType)],
        fileNameOverrides: [download.fileName],
        sharePositionOrigin: _shareOrigin(),
      ),
    );
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Rect _shareOrigin() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : box.localToGlobal(Offset.zero) & box.size;
  }

  String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];

  String _lagosDate(DateTime value) {
    final lagos = value.toUtc().add(const Duration(hours: 1));
    return '${lagos.day.toString().padLeft(2, '0')} ${_month(lagos.month)} ${lagos.year}';
  }

  int _weekNumber(DateTime date) {
    final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
    final jan4 = DateTime(thursday.year, 1, 4);
    final firstThursday = jan4.add(
      Duration(days: DateTime.thursday - jan4.weekday),
    );
    return 1 + thursday.difference(firstThursday).inDays ~/ 7;
  }
}

class _FieldSpec {
  const _FieldSpec(
    this.label, {
    this.hint,
    this.date = false,
    this.numeric = false,
    this.signed = false,
    this.secret = false,
  });
  final String label;
  final String? hint;
  final bool date;
  final bool numeric;
  final bool signed;
  final bool secret;
}

class _ExpenseDraft {
  _ExpenseDraft({DateTime? date}) : date = date ?? DateTime.now();

  DateTime date;
  final category = TextEditingController();
  final description = TextEditingController();
  final payee = TextEditingController();
  final amount = TextEditingController();

  void dispose() {
    category.dispose();
    description.dispose();
    payee.dispose();
    amount.dispose();
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: error ? VestryColors.redWash : VestryColors.mint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: error ? VestryColors.red : VestryColors.forestDark,
        fontSize: 11,
        height: 1.45,
      ),
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.details,
    required this.amount,
  });
  final String title;
  final String details;
  final String amount;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(details),
      trailing: Text(
        amount,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    ),
  );
}

class _ReportLine extends StatelessWidget {
  const _ReportLine({
    required this.label,
    required this.amount,
    this.strong = false,
  });
  final String label;
  final String amount;
  final bool strong;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: strong ? VestryColors.ink : VestryColors.muted,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            color: strong ? VestryColors.forest : VestryColors.ink,
          ),
        ),
      ],
    ),
  );
}
