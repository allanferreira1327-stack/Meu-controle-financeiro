import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = FinanceStore();
  await store.load();
  runApp(MeuControleApp(store: store));
}

class FinanceStore extends ChangeNotifier {
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> goals = [];
  bool dark = true;
  String language = 'pt';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    accounts = (jsonDecode(p.getString('accounts') ?? '[]') as List)
        .map((e) => Map<String, dynamic>.from(e)).toList();
    goals = (jsonDecode(p.getString('goals') ?? '[]') as List)
        .map((e) => Map<String, dynamic>.from(e)).toList();
    dark = p.getBool('dark') ?? true;
    language = p.getString('language') ?? 'pt';
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('accounts', jsonEncode(accounts));
    await p.setString('goals', jsonEncode(goals));
    await p.setBool('dark', dark);
    await p.setString('language', language);
    notifyListeners();
  }

  double get income => accounts.where((a) => a['kind'] == 'Entrada' && a['status'] == 'Pago')
      .fold(0.0, (s, a) => s + (a['amount'] as num).toDouble());
  double get expense => accounts.where((a) => a['kind'] == 'Despesa' && a['status'] == 'Pago')
      .fold(0.0, (s, a) => s + (a['amount'] as num).toDouble());
  double get balance => income - expense;
}

class MeuControleApp extends StatelessWidget {
  final FinanceStore store;
  const MeuControleApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (_, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Meu Controle',
      themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF276EF1), brightness: Brightness.light, useMaterial3: true),
      darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF7C9CFF), brightness: Brightness.dark, useMaterial3: true),
      home: HomePage(store: store),
    ),
  );
}

class HomePage extends StatefulWidget {
  final FinanceStore store;
  const HomePage({super.key, required this.store});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pages = [Dashboard(store: s), AccountsPage(store: s), GoalsPage(store: s), ReportsPage(store: s), SettingsPage(store: s)];
    return Scaffold(
      appBar: AppBar(title: const Text('Meu Controle')),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Contas'),
          NavigationDestination(icon: Icon(Icons.savings_outlined), label: 'Cofrinho'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: 'Relatórios'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Ajustes'),
        ],
      ),
    );
  }
}

String money(double v) => NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(v);

class Dashboard extends StatelessWidget {
  final FinanceStore store;
  const Dashboard({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final pending = store.accounts.where((a) => a['status'] != 'Pago').length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Saldo confirmado'),
        const SizedBox(height: 8),
        Text(money(store.balance), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _metric('Entradas pagas', money(store.income), Colors.green)),
          Expanded(child: _metric('Despesas pagas', money(store.expense), Colors.red)),
        ])
      ]))),
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.notifications_active_outlined), title: const Text('Contas para acompanhar'), subtitle: Text('$pending pendente(s) ou vencida(s)'))),
      const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('Acesso rápido', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      Card(child: ListTile(leading: const Icon(Icons.receipt_long), title: const Text('Adicionar lançamento'), trailing: const Icon(Icons.add), onTap: () => addAccount(context, store))),
      Card(child: ListTile(leading: const Icon(Icons.savings), title: const Text('Criar cofrinho'), trailing: const Icon(Icons.add), onTap: () => addGoal(context, store))),
    ]);
  }
  Widget _metric(String label, String value, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 12)),
    Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
  ]);
}

class AccountsPage extends StatelessWidget {
  final FinanceStore store;
  const AccountsPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton(onPressed: () => addAccount(context, store), child: const Icon(Icons.add)),
    body: store.accounts.isEmpty
      ? const Center(child: Text('Nenhum lançamento cadastrado.\nToque em + para adicionar.', textAlign: TextAlign.center))
      : ListView.builder(padding: const EdgeInsets.all(12), itemCount: store.accounts.length, itemBuilder: (_, i) {
          final a = store.accounts[i];
          return Card(child: ListTile(
            leading: Icon(a['kind'] == 'Entrada' ? Icons.arrow_downward : Icons.arrow_upward,
              color: a['kind'] == 'Entrada' ? Colors.green : Colors.red),
            title: Text(a['name']),
            subtitle: Text('${a['kind']} • ${a['status']} • ${a['due']} • ${money((a['amount'] as num).toDouble())}'),
            isThreeLine: true,
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'Excluir') store.accounts.removeAt(i);
                else a['status'] = v;
                await store.save();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'Pendente', child: Text('Marcar pendente')),
                PopupMenuItem(value: 'Vencida', child: Text('Marcar vencida')),
                PopupMenuItem(value: 'Pago', child: Text('Confirmar como pago')),
                PopupMenuItem(value: 'Excluir', child: Text('Excluir')),
              ],
            ),
          ));
        }),
  );
}

class GoalsPage extends StatelessWidget {
  final FinanceStore store;
  const GoalsPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton(onPressed: () => addGoal(context, store), child: const Icon(Icons.add)),
    body: store.goals.isEmpty
      ? const Center(child: Text('Você ainda não criou um cofrinho.\nToque em + para começar.', textAlign: TextAlign.center))
      : ListView.builder(padding: const EdgeInsets.all(12), itemCount: store.goals.length, itemBuilder: (_, i) {
          final g = store.goals[i];
          final saved = (g['saved'] as num).toDouble();
          final target = (g['target'] as num).toDouble();
          final progress = target <= 0 ? 0.0 : (saved / target).clamp(0.0, 1.0);
          return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            ListTile(leading: const Icon(Icons.savings_outlined), title: Text(g['name']),
              subtitle: Text('${money(saved)} de ${money(target)} • ${g['status']}'),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'deposit') {
                    final c = TextEditingController();
                    final amount = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
                      title: const Text('Adicionar valor guardado'),
                      content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Valor em R\$')),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.replaceAll(',', '.'))), child: const Text('Confirmar'))],
                    ));
                    if (amount != null && amount > 0) g['saved'] = saved + amount;
                  } else if (v == 'delete') { store.goals.removeAt(i); }
                  else { g['status'] = v; }
                  await store.save();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'deposit', child: Text('Adicionar valor guardado')),
                  PopupMenuItem(value: 'Pendente', child: Text('Marcar pendente')),
                  PopupMenuItem(value: 'Vencida', child: Text('Marcar vencida')),
                  PopupMenuItem(value: 'Pago', child: Text('Marcar pago')),
                  PopupMenuItem(value: 'delete', child: Text('Excluir')),
                ],
              )),
            LinearProgressIndicator(value: progress),
          ])));
        }),
  );
}

class ReportsPage extends StatelessWidget {
  final FinanceStore store;
  const ReportsPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Resumo financeiro', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    Card(child: ListTile(title: const Text('Entradas confirmadas'), trailing: Text(money(store.income)))),
    Card(child: ListTile(title: const Text('Despesas confirmadas'), trailing: Text(money(store.expense)))),
    Card(child: ListTile(title: const Text('Saldo'), trailing: Text(money(store.balance)))),
    const Padding(padding: EdgeInsets.only(top: 12), child: Text('Os valores consideram somente lançamentos marcados como pagos.')),
  ]);
}

class SettingsPage extends StatelessWidget {
  final FinanceStore store;
  const SettingsPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    SwitchListTile(title: const Text('Tema escuro'), subtitle: const Text('O tema escuro vem ativado por padrão.'), value: store.dark,
      onChanged: (v) async { store.dark = v; await store.save(); }),
    ListTile(title: const Text('Idioma'), subtitle: const Text('Seletor preparado; traduções completas ainda serão implementadas.'),
      trailing: DropdownButton<String>(value: store.language,
        items: const [DropdownMenuItem(value: 'pt', child: Text('Português')), DropdownMenuItem(value: 'es', child: Text('Español')), DropdownMenuItem(value: 'en', child: Text('English'))],
        onChanged: (v) async { if (v != null) { store.language = v; await store.save(); } })),
    const Divider(),
    const ListTile(title: Text('Meu Controle'), subtitle: Text('Base inicial de desenvolvimento')),
    const ListTile(title: Text('Armazenamento'), subtitle: Text('Nesta versão, os dados ficam somente neste aparelho.')),
  ]);
}

Future<void> addAccount(BuildContext context, FinanceStore store) async {
  final name = TextEditingController();
  final amount = TextEditingController();
  String kind = 'Despesa', status = 'Pendente';
  final result = await showDialog<Map<String, dynamic>>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
    title: const Text('Novo lançamento'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome')),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Valor em R\$')),
      DropdownButtonFormField<String>(value: kind, decoration: const InputDecoration(labelText: 'Tipo'),
        items: const [DropdownMenuItem(value: 'Despesa', child: Text('Despesa')), DropdownMenuItem(value: 'Entrada', child: Text('Entrada'))],
        onChanged: (v) => set(() => kind = v ?? 'Despesa')),
      DropdownButtonFormField<String>(value: status, decoration: const InputDecoration(labelText: 'Situação'),
        items: const [DropdownMenuItem(value: 'Pendente', child: Text('Pendente')), DropdownMenuItem(value: 'Vencida', child: Text('Vencida')), DropdownMenuItem(value: 'Pago', child: Text('Pago'))],
        onChanged: (v) => set(() => status = v ?? 'Pendente')),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
      FilledButton(onPressed: () {
        final n = double.tryParse(amount.text.replaceAll(',', '.'));
        if (name.text.trim().isNotEmpty && n != null && n > 0) Navigator.pop(ctx, {'name': name.text.trim(), 'amount': n, 'kind': kind, 'status': status, 'due': 'Sem data'});
      }, child: const Text('Salvar'))],
  )));
  if (result != null) { store.accounts.add(result); await store.save(); }
}

Future<void> addGoal(BuildContext context, FinanceStore store) async {
  final name = TextEditingController();
  final target = TextEditingController();
  final result = await showDialog<Map<String, dynamic>>(context: context, builder: (ctx) => AlertDialog(
    title: const Text('Novo cofrinho'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome do objetivo')),
      TextField(controller: target, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Meta em R\$')),
    ]),
    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
      FilledButton(onPressed: () {
        final n = double.tryParse(target.text.replaceAll(',', '.'));
        if (name.text.trim().isNotEmpty && n != null && n > 0) Navigator.pop(ctx, {'name': name.text.trim(), 'target': n, 'saved': 0.0, 'status': 'Pendente'});
      }, child: const Text('Salvar'))],
  ));
  if (result != null) { store.goals.add(result); await store.save(); }
}
