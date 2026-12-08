import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../core/models/parish_role.dart';
import '../../core/money.dart';
import '../../core/network/api_exception.dart';
import '../finance/financial_providers.dart';
import '../finance/financial_records.dart';
import '../parish/parish_providers.dart';
import '../../theme/vestry_theme.dart';

class _NavIcon extends StatelessWidget {
  const _NavIcon({required this.asset, this.selected = false});

  final String asset;
  final bool selected;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: 21,
    height: 21,
    colorFilter: ColorFilter.mode(
      selected ? VestryColors.forest : VestryColors.muted,
      BlendMode.srcIn,
    ),
    semanticsLabel: 'Navigation icon',
  );
}

class VestryShell extends ConsumerStatefulWidget {
  const VestryShell({super.key});

  @override
  ConsumerState<VestryShell> createState() => _VestryShellState();
}

class _VestryShellState extends ConsumerState<VestryShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider).asData?.value;
    final roles = session?.roles ?? const <ParishRole>[];
    final role = ref.watch(activeRoleProvider) ?? ParishRole.viewer;
    final pages = [
      OverviewPage(
        role: role,
        name: session?.user?.name ?? '',
        parishName: session?.parish?.name ?? '',
        onNavigate: _goTo,
        onAction: _showDemoAction,
      ),
      TransactionPage(
        title: 'Income',
        role: role,
        isIncome: true,
        onAction: _showDemoAction,
      ),
      TransactionPage(
        title: 'Expenses',
        role: role,
        isIncome: false,
        onAction: _showDemoAction,
      ),
      ReportsPage(onAction: _showDemoAction),
      ParishPage(
        role: role,
        parishName: session?.parish?.name ?? 'Your parish',
        userName: session?.user?.name ?? '',
        email: session?.user?.email ?? '',
        onAction: _showDemoAction,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: _tab == 0 ? 0 : 64,
        leading: _tab == 0
            ? null
            : Padding(
          padding: const EdgeInsets.only(left: 20),
          child: IconButton.filledTonal(
            onPressed: () => _goTo(_tab == 0 ? 4 : 0),
            icon: SvgPicture.asset(
              'assets/icons/back.svg',
              width: 22,
              height: 22,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: VestryColors.ink,
              minimumSize: const Size(42, 42),
            ),
          ),
        ),
        title: Text(session?.parish?.name ?? 'Parish'),
        actions: [
          if (roles.length > 1)
            PopupMenuButton<ParishRole>(
              tooltip: 'Switch active role',
              initialValue: role,
              onSelected: (value) =>
                  ref.read(activeRoleProvider.notifier).select(value),
              itemBuilder: (context) => roles
                  .map(
                    (availableRole) => PopupMenuItem(
                      value: availableRole,
                      child: Text(availableRole.label),
                    ),
                  )
                  .toList(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: VestryColors.mint,
                  child: Text(
                    role.label.substring(0, 1),
                    style: const TextStyle(
                      color: VestryColors.forest,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: _NavIcon(asset: 'assets/icons/home.svg'),
            selectedIcon: _NavIcon(
              asset: 'assets/icons/home.svg',
              selected: true,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: _NavIcon(asset: 'assets/icons/income.svg'),
            selectedIcon: _NavIcon(
              asset: 'assets/icons/income.svg',
              selected: true,
            ),
            label: 'Income',
          ),
          NavigationDestination(
            icon: _NavIcon(asset: 'assets/icons/expenses.svg'),
            selectedIcon: _NavIcon(
              asset: 'assets/icons/expenses.svg',
              selected: true,
            ),
            label: 'Expenses',
          ),
          NavigationDestination(
            icon: _NavIcon(asset: 'assets/icons/reports.svg'),
            selectedIcon: _NavIcon(
              asset: 'assets/icons/reports.svg',
              selected: true,
            ),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: _NavIcon(asset: 'assets/icons/parish.svg'),
            selectedIcon: _NavIcon(
              asset: 'assets/icons/parish.svg',
              selected: true,
            ),
            label: 'Parish',
          ),
        ],
      ),
    );
  }

  void _goTo(int index) => setState(() => _tab = index);

  void _showDemoAction(String action) {
    if (action == 'Sign out') {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sign out?'),
          content: const Text(
            'You will leave this demo session and return to sign in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                _signOut();
              },
              child: const Text('Sign out'),
            ),
          ],
        ),
      );
      return;
    }
    context.push('/flow', extra: action);
  }

  Future<void> _signOut() async {
    try {
      await ref.read(apiClientProvider).logout();
    } on ApiException {
      // ApiClient always clears the local session, including offline sign-out.
    }
    ref.invalidate(appSessionProvider);
    if (mounted) context.go('/sign-in');
  }
}

class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({
    required this.role,
    required this.name,
    required this.parishName,
    required this.onNavigate,
    required this.onAction,
    super.key,
  });
  final ParishRole role;
  final String name;
  final String parishName;
  final ValueChanged<int> onNavigate;
  final ValueChanged<String> onAction;
  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends ConsumerState<OverviewPage> {
  late ReportPeriod _period;
  @override
  void initState() {
    super.initState();
    _period = ReportPeriod.currentMonthInLagos();
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(incomeExpenditureSummaryProvider(_period));
    final firstName = widget.name.trim().isEmpty
        ? ''
        : widget.name.trim().split(' ').first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 28),
      children: [
        Text(
          firstName.isEmpty ? 'Good morning' : 'Good morning, $firstName',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: VestryColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${widget.role.label}  ·  ${widget.parishName.isEmpty ? 'Your parish' : widget.parishName}',
          style: const TextStyle(color: VestryColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 20),
        const Text(
          'Reporting period  ·  Africa/Lagos',
          style: TextStyle(color: VestryColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 7),
        _PeriodSelector(
          period: _period,
          onChanged: (period) => setState(() => _period = period),
        ),
        const SizedBox(height: 22),
        report.when(
          data: (summary) =>
              _BalanceCard(summary: summary, onTap: () => widget.onNavigate(3)),
          loading: () => const _OverviewLoadingCard(),
          error: (error, stackTrace) => _OverviewErrorCard(
            message: error is ApiException
                ? error.message
                : 'Could not load the financial summary.',
            onRetry: () =>
                ref.invalidate(incomeExpenditureSummaryProvider(_period)),
          ),
        ),
        const SizedBox(height: 20),
        if (widget.role == ParishRole.treasurer) ...[
          const _SectionHeading(title: 'Quick actions'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.add_rounded,
                  title: 'Record income',
                  onTap: () => widget.onAction('Record income'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickAction(
                  icon: Icons.north_east_rounded,
                  title: 'Record expense',
                  onTap: () => widget.onAction('Record expense'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
        ],
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.fact_check_outlined,
              color: VestryColors.forest,
            ),
            title: Text(
              widget.role == ParishRole.treasurer
                  ? 'Expense batches'
                  : 'Expenses and approvals',
            ),
            subtitle: const Text('Review status and approval decisions'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => widget.onNavigate(2),
          ),
        ),
        const SizedBox(height: 22),
        _SectionHeading(
          title: 'Financial records',
          trailing: 'Income',
          onTrailing: () => widget.onNavigate(1),
        ),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.receipt_long_outlined,
              color: VestryColors.forest,
            ),
            title: const Text('Income and expenditure'),
            subtitle: Text('Showing ${_period.label}'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => widget.onNavigate(3),
          ),
        ),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.period, required this.onChanged});
  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onChanged;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: () async {
        final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2010),
          lastDate: DateTime(2035),
          initialDateRange: DateTimeRange(start: period.from, end: period.to),
        );
        if (range != null) {
          onChanged(
            ReportPeriod(
              from: DateTime(
                range.start.year,
                range.start.month,
                range.start.day,
              ),
              to: DateTime(range.end.year, range.end.month, range.end.day),
            ),
          );
        }
      },
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          border: Border.all(color: VestryColors.line),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            Text(
              period.label,
              style: const TextStyle(fontSize: 14, color: VestryColors.ink),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    ),
  );
}

class _OverviewLoadingCard extends StatelessWidget {
  const _OverviewLoadingCard();
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 215,
    child: Card(child: Center(child: CircularProgressIndicator())),
  );
}

class _OverviewErrorCard extends StatelessWidget {
  const _OverviewErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Financial summary unavailable',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(message, style: const TextStyle(color: VestryColors.muted)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onRetry, child: const Text('Retry')),
          ),
        ],
      ),
    ),
  );
}

class TransactionPage extends ConsumerStatefulWidget {
  const TransactionPage({
    required this.title,
    required this.role,
    required this.isIncome,
    required this.onAction,
    super.key,
  });
  final String title;
  final ParishRole role;
  final bool isIncome;
  final ValueChanged<String> onAction;

  @override
  ConsumerState<TransactionPage> createState() => _TransactionPageState();
}

class _TransactionPageState extends ConsumerState<TransactionPage> {
  late ReportPeriod _period;
  int _offset = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _period = ReportPeriod.currentMonthInLagos();
  }

  RecordsQuery get _query => RecordsQuery(
    from: _period.fromQuery,
    to: _period.toQuery,
    offset: _offset,
  );

  @override
  Widget build(BuildContext context) {
    final canCreate = widget.role == ParishRole.treasurer;
    final title = widget.isIncome ? 'Income entries' : 'Expense requests';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (canCreate)
              IconButton.filledTonal(
                tooltip: 'Record ${widget.isIncome ? 'income' : 'expense'}',
                onPressed: () => widget.onAction(
                  'Record ${widget.isIncome ? 'income' : 'expense'}',
                ),
                icon: const Icon(Icons.add_rounded),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.isIncome
              ? 'A clear record of parish giving.'
              : 'Track requests and approval progress.',
          style: const TextStyle(color: VestryColors.muted),
        ),
        const SizedBox(height: 12),
        _PeriodSelector(
          period: _period,
          onChanged: (value) => setState(() {
            _period = value;
            _offset = 0;
          }),
        ),
        const SizedBox(height: 16),
        if (widget.isIncome) _incomeList() else _batchList(),
      ],
    );
  }

  Widget _incomeList() {
    final records = ref.watch(incomeRecordsProvider(_query));
    return records.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, stack) => _loadError(
        error,
        () => ref.invalidate(incomeRecordsProvider(_query)),
      ),
      data: (page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.entries.isEmpty)
            const _EmptyRecords(text: 'No income entries in this date range.'),
          for (final entry in page.entries)
            Card(
              child: ListTile(
                leading: Icon(
                  entry.correctionOfId == null
                      ? Icons.south_west_rounded
                      : Icons.edit_note_rounded,
                  color: entry.amount.kobo < 0
                      ? VestryColors.red
                      : VestryColors.forest,
                ),
                title: Text(
                  entry.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${entry.category} · ${_dateLabel(entry.occurredAt)} · ${entry.entryType}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: VestryColors.muted,
                  ),
                ),
                trailing: Text(
                  entry.amount.formatted,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                onTap: () => _showIncomeDetails(entry),
              ),
            ),
          _pagination(page.total, page.entries.length),
        ],
      ),
    );
  }

  Widget _batchList() {
    final batches = ref.watch(expenseBatchesProvider(_query));
    return batches.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, stack) => _loadError(
        error,
        () => ref.invalidate(expenseBatchesProvider(_query)),
      ),
      data: (page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.role != ParishRole.treasurer)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Chairman and Minister each decide once on every batch. Both approvals are required before payment.',
                style: TextStyle(color: VestryColors.muted, fontSize: 12),
              ),
            ),
          if (page.batches.isEmpty)
            const _EmptyRecords(text: 'No expense batches in this date range.'),
          for (final batch in page.batches) _batchCard(batch),
          _pagination(page.total, page.batches.length),
        ],
      ),
    );
  }

  Widget _batchCard(ExpenseBatch batch) {
    final roles =
        ref.read(appSessionProvider).asData?.value.roles ??
        const <ParishRole>[];
    final approvals = [
      ...batch.approvals,
      for (final expense in batch.expenses) ...expense.approvals,
    ];
    final approvalForRole = approvals.any(
      (approval) => approval.role == widget.role.name.toUpperCase(),
    );
    final noApprovals = approvals.isEmpty;
    final canDecide =
        (widget.role == ParishRole.chairman ||
            widget.role == ParishRole.minister) &&
        batch.status == 'PENDING' &&
        !approvalForRole;
    final canPay =
        widget.role == ParishRole.treasurer && batch.status == 'APPROVED';
    final canDelete =
        widget.role == ParishRole.treasurer &&
        batch.status == 'PENDING' &&
        noApprovals;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text(
          '${batch.expenses.length} ${batch.expenses.length == 1 ? 'expense' : 'expenses'} · ${batch.total.formatted}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: Text(
          '${batch.status} · ${batch.createdAt == null ? 'Date unavailable' : _dateLabel(batch.createdAt!)}',
          style: const TextStyle(color: VestryColors.muted, fontSize: 11),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          for (final expense in batch.expenses)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                expense.description,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${expense.category} · ${expense.payee} · ${expense.status}',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    expense.amount.formatted,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  if (canDelete && expense.status == 'PENDING')
                    IconButton(
                      tooltip: 'Delete this pending expense',
                      onPressed: _busy ? null : () => _deleteExpense(expense),
                      icon: const Icon(Icons.delete_outline, size: 19),
                    ),
                ],
              ),
            ),
          for (final approval in batch.approvals)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                approval.decision == 'APPROVED'
                    ? Icons.check_circle_outline
                    : Icons.cancel_outlined,
                size: 18,
                color: approval.decision == 'APPROVED'
                    ? VestryColors.forest
                    : VestryColors.red,
              ),
              title: Text(
                '${approval.role}: ${approval.decision}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${approval.approverName ?? 'Approver'} · ${_dateLabel(approval.actedAt)}',
                style: const TextStyle(fontSize: 10),
              ),
            ),
          if (canDecide)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _decide(batch, 'REJECTED', roles),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _decide(batch, 'APPROVED', roles),
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          if (canPay)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _markPaid(batch),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Mark entire batch paid'),
              ),
            ),
          if (canDelete)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _deleteBatch(batch),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete untouched batch'),
              ),
            ),
          if (batch.status == 'PENDING' &&
              !noApprovals &&
              widget.role == ParishRole.treasurer)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'This batch cannot be deleted after an approver has acted.',
                style: TextStyle(color: VestryColors.muted, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pagination(int total, int count) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        'Showing ${count == 0 ? 0 : _offset + 1}–${_offset + count} of $total',
        style: const TextStyle(color: VestryColors.muted, fontSize: 11),
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Previous page',
            onPressed: _offset == 0
                ? null
                : () =>
                      setState(() => _offset = (_offset - 50).clamp(0, total)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: _offset + count >= total
                ? null
                : () => setState(() => _offset += 50),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    ],
  );

  Widget _loadError(Object error, VoidCallback retry) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error is ApiException ? error.message : 'Could not load records.',
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: retry, child: const Text('Retry')),
          ),
        ],
      ),
    ),
  );

  Future<void> _decide(
    ExpenseBatch batch,
    String decision,
    List<ParishRole> roles,
  ) async {
    final approved = decision == 'APPROVED';
    final confirmed = await _confirm(
      title: '${approved ? 'Approve' : 'Reject'} batch?',
      message:
          '${approved ? 'Approve' : 'Reject'} ${batch.expenses.length} expense(s), totalling ${batch.total.formatted}, as ${widget.role.label}? This decision cannot be changed.',
      action: approved ? 'Approve' : 'Reject',
    );
    if (!confirmed || !mounted) return;
    await _mutate(
      () => ref
          .read(vestryApiProvider)
          .decideExpenseBatch(
            batchId: batch.id,
            decision: decision,
            actingRole: widget.role,
            availableRoles: roles,
          ),
    );
  }

  Future<void> _markPaid(ExpenseBatch batch) async {
    final confirmed = await _confirm(
      title: 'Mark batch paid?',
      message:
          'Record payment for ${batch.expenses.length} expense(s), totalling ${batch.total.formatted}? This applies to the whole batch.',
      action: 'Mark paid',
    );
    if (!confirmed || !mounted) return;
    await _mutate(
      () => ref.read(vestryApiProvider).markExpenseBatchPaid(batch.id),
    );
  }

  Future<void> _deleteBatch(ExpenseBatch batch) async {
    final confirmed = await _confirm(
      title: 'Delete pending batch?',
      message:
          'Delete ${batch.expenses.length} pending expense(s), totalling ${batch.total.formatted}? This cannot be undone.',
      action: 'Delete',
    );
    if (!confirmed || !mounted) return;
    await _mutate(
      () => ref.read(vestryApiProvider).deleteExpenseBatch(batch.id),
    );
  }

  Future<void> _deleteExpense(ExpenseRecord expense) async {
    final confirmed = await _confirm(
      title: 'Delete this pending expense?',
      message:
          'Delete “${expense.description}” for ${expense.amount.formatted}? This cannot be undone.',
      action: 'Delete expense',
    );
    if (!confirmed || !mounted) return;
    await _mutate(() => ref.read(vestryApiProvider).deleteExpense(expense.id));
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _mutate(Future<Object?> Function() request) async {
    setState(() => _busy = true);
    try {
      await request();
      ref.invalidate(expenseBatchesProvider);
      ref.invalidate(incomeExpenditureSummaryProvider);
      ref.invalidate(journalReportProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Expense batch updated.')));
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showIncomeDetails(IncomeRecord entry) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.description,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '${entry.category} · ${_dateLabel(entry.occurredAt)} · ${entry.entryType}',
              ),
              const SizedBox(height: 6),
              Text(
                entry.amount.formatted,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
              if (entry.correctionOfId != null)
                Text(
                  'Correction of ${entry.correctionOfId}',
                  style: const TextStyle(color: VestryColors.muted),
                ),
              if (widget.role == ParishRole.treasurer &&
                  entry.entryType == 'INCOME' &&
                  entry.correctionOfId == null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _correctIncome(entry);
                  },
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Record correction'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _correctIncome(IncomeRecord original) async {
    final description = TextEditingController();
    final amount = TextEditingController();
    var type = 'REVERSAL';
    final occurredAt = DateTime.now().toUtc().add(const Duration(hours: 1));
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Correct income'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const [
                  DropdownMenuItem(value: 'REVERSAL', child: Text('Reversal')),
                  DropdownMenuItem(
                    value: 'ADJUSTMENT',
                    child: Text('Adjustment'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => type = value);
                },
              ),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Signed amount (NGN)',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The server checks that a correction does not make the original balance negative.',
                style: TextStyle(fontSize: 11, color: VestryColors.muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  final parsed = Money.parse(amount.text);
                  if (parsed.kobo == 0 ||
                      (type == 'REVERSAL' && parsed.kobo >= 0) ||
                      description.text.trim().isEmpty) {
                    throw const FormatException();
                  }
                  Navigator.pop(context, {
                    'entryType': type,
                    'occurredAt': _dateOnly(occurredAt),
                    'description': description.text.trim(),
                    'amount': parsed.decimalString,
                  });
                } on FormatException {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Enter a non-zero amount; reversals must be negative.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Save correction'),
            ),
          ],
        ),
      ),
    );
    description.dispose();
    amount.dispose();
    if (result == null || !mounted) return;
    try {
      await ref.read(vestryApiProvider).correctIncome(original.id, result);
      ref.invalidate(incomeRecordsProvider);
      ref.invalidate(incomeExpenditureSummaryProvider);
      ref.invalidate(journalReportProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Income correction recorded.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  String _dateLabel(DateTime date) {
    final lagos = date.toUtc().add(const Duration(hours: 1));
    return '${lagos.day.toString().padLeft(2, '0')} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][lagos.month - 1]} ${lagos.year}';
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class _EmptyRecords extends StatelessWidget {
  const _EmptyRecords({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: VestryColors.muted),
        ),
      ),
    ),
  );
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({required this.onAction, super.key});
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
    children: [
      Text(
        'Reports & returns',
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      const Text(
        'Financial records for your parish, all in one place.',
        style: TextStyle(color: VestryColors.muted),
      ),
      const SizedBox(height: 20),
      const _SectionHeading(title: 'Financial reports'),
      const SizedBox(height: 10),
      _ReportTile(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Income & expenditure',
        subtitle: 'Income, paid expenses and balance',
        onTap: () => onAction('Income & expenditure report'),
      ),
      const SizedBox(height: 10),
      _ReportTile(
        icon: Icons.receipt_long_outlined,
        title: 'Transaction journal',
        subtitle: 'A dated record of every transaction',
        onTap: () => onAction('Transaction journal'),
      ),
      const SizedBox(height: 24),
      const _SectionHeading(title: 'Church court returns'),
      const SizedBox(height: 10),
      _ReportTile(
        icon: Icons.description_outlined,
        title: 'D1 weekly return',
        subtitle: 'Standard income for a selected Sunday',
        onTap: () => onAction('D1 weekly return'),
      ),
      const SizedBox(height: 10),
      _ReportTile(
        icon: Icons.description_outlined,
        title: 'D2 weekly return',
        subtitle: 'General Assembly, Synod and Presbytery',
        onTap: () => onAction('D2 weekly return'),
      ),
      const SizedBox(height: 18),
      const _PrototypeNote(),
    ],
  );
}

class ParishPage extends ConsumerWidget {
  const ParishPage({
    required this.role,
    required this.parishName,
    required this.userName,
    required this.email,
    required this.onAction,
    super.key,
  });
  final ParishRole role;
  final String parishName;
  final String userName;
  final String email;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(parishProfileProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Text(
          'Your parish',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 15),
        profile.when(
          loading: () => Card(
            child: ListTile(
              leading: const Icon(
                Icons.church_rounded,
                color: VestryColors.forest,
              ),
              title: Text(parishName),
              subtitle: const Text('Loading parish details…'),
            ),
          ),
          error: (error, stack) => Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: const Text('Parish profile unavailable'),
              subtitle: Text(
                error is ApiException
                    ? error.message
                    : 'Could not load the profile.',
              ),
              trailing: IconButton(
                onPressed: () => ref.invalidate(parishProfileProvider),
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
          data: (parish) => Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (parish.logoUrl != null && parish.logoUrl!.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            parish.logoUrl!,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => const Icon(
                              Icons.church_rounded,
                              color: VestryColors.forest,
                              size: 40,
                            ),
                          ),
                        )
                      else
                        const Icon(
                          Icons.church_rounded,
                          color: VestryColors.forest,
                          size: 40,
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          parish.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (role == ParishRole.chairman)
                        IconButton(
                          tooltip: 'Edit parish',
                          onPressed: () => onAction('Edit parish profile'),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Currency · ${parish.currencyCode}',
                    style: const TextStyle(
                      color: VestryColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  if (parish.synodName != null)
                    Text(
                      'Synod · ${parish.synodName}',
                      style: const TextStyle(
                        color: VestryColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  if (parish.presbyteryName != null)
                    Text(
                      'Presbytery · ${parish.presbyteryName}',
                      style: const TextStyle(
                        color: VestryColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  if (parish.congregationName != null)
                    Text(
                      'Congregation · ${parish.congregationName}',
                      style: const TextStyle(
                        color: VestryColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const _SectionHeading(title: 'Parish administration'),
        const SizedBox(height: 10),
        _SettingTile(
          icon: Icons.info_outline_rounded,
          title: 'Parish profile',
          subtitle: 'Church name and court-return details',
          onTap: () => onAction('Parish profile'),
        ),
        const SizedBox(height: 9),
        _SettingTile(
          icon: Icons.badge_outlined,
          title: 'Officers & role holders',
          subtitle: 'Chairman, Minister and Treasurer',
          onTap: () => onAction('Officers & role holders'),
        ),
        if (role == ParishRole.chairman) ...[
          const SizedBox(height: 9),
          _SettingTile(
            icon: Icons.swap_horiz_rounded,
            title: 'Transfer a role',
            subtitle: 'Account discovery needs a backend directory endpoint',
            onTap: () => onAction('Transfer role'),
          ),
          const SizedBox(height: 9),
          _SettingTile(
            icon: Icons.mail_outline_rounded,
            title: 'Invitations',
            subtitle: 'Invite a Minister or Treasurer',
            onTap: () => onAction('Invitations'),
          ),
          const SizedBox(height: 9),
          _SettingTile(
            icon: Icons.image_outlined,
            title: 'Parish logo',
            subtitle: 'Upload or replace the parish logo',
            onTap: () => onAction('Parish logo'),
          ),
        ],
        const SizedBox(height: 22),
        const _SectionHeading(title: 'Account'),
        const SizedBox(height: 10),
        _SettingTile(
          icon: Icons.lock_outline_rounded,
          title: 'Account & security',
          subtitle: userName.isEmpty ? email : '$userName · $email',
          onTap: () => onAction('Account & security'),
        ),
        const SizedBox(height: 9),
        _SettingTile(
          icon: Icons.logout_rounded,
          title: 'Sign out',
          subtitle: 'End this session on this device',
          onTap: () => onAction('Sign out'),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary, required this.onTap});
  final IncomeExpenditureSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: VestryColors.forest,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Net movement this month',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 22),
            Text(
              summary.surplusOrDeficit.formatted,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Income less paid expenses  ·  not a cash balance',
              style: TextStyle(color: Color(0xFFEAF1FF), fontSize: 11),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _BalanceMetric(
                    label: 'Income',
                    amount: summary.income.formatted,
                  ),
                ),
                Expanded(
                  child: _BalanceMetric(
                    label: 'Paid expenses',
                    amount: summary.expenditure.formatted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _BalanceMetric extends StatelessWidget {
  const _BalanceMetric({required this.label, required this.amount});
  final String label;
  final String amount;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: Color(0xFFEAF1FF), fontSize: 11),
      ),
      const SizedBox(height: 5),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          amount,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: FilledButton.tonalIcon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: VestryColors.forest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.trailing, this.onTrailing});
  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: VestryColors.ink,
          ),
        ),
      ),
      if (trailing != null)
        TextButton(
          onPressed: onTrailing,
          child: Text(trailing!, style: const TextStyle(fontSize: 12)),
        ),
    ],
  );
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: VestryColors.forest),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: VestryColors.muted, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: VestryColors.forest),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: VestryColors.muted, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

class _PrototypeNote extends StatelessWidget {
  const _PrototypeNote();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 15,
          color: VestryColors.muted,
        ),
        const SizedBox(width: 7),
        const Expanded(
          child: Text(
            'Some live transaction details are waiting on the backend list response contract.',
            style: TextStyle(
              color: VestryColors.muted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
