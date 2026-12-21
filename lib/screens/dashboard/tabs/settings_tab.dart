import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/tr.dart';
import '../../../dashboard_data.dart';
import '../../../l10n/app_localizations.dart';
import '../../../main.dart';
import '../../../models/farm_store.dart';
import '../../../models/farmer.dart';
import '../../../services/account_service.dart';
import '../../../widgets/common_widgets.dart';
import '../../../services/supabase_service.dart';
import '../../farmer_login_screen.dart';
import '../dialogs/privacy_policy_dialog.dart';

/// Settings: profile, wika, laki ng teksto, mga abiso, tulong, data at pinagkukunan, privacy, tungkol, at log out.
class SettingsTab extends StatefulWidget {
  final DashboardProvider p;
  const SettingsTab({super.key, required this.p});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  Farmer? _directFarmer;

  @override
  void initState() {
    super.initState();
    _fetchDirectFromSupabase();
  }

  @override
  void didUpdateWidget(covariant SettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.p.currentUsername != widget.p.currentUsername || oldWidget.p.phoneNumber != widget.p.phoneNumber) {
      _fetchDirectFromSupabase();
    }
  }

  Future<void> _fetchDirectFromSupabase() async {
    final userKey = (widget.p.currentUsername ?? '').trim().toLowerCase();
    final phoneKey = widget.p.phoneNumber.trim().replaceAll(RegExp(r'\D'), '');

    if (userKey.isEmpty && phoneKey.isEmpty) return;

    try {
      final res = await SupabaseService.client.from('farmers').select();
      if (res.isNotEmpty && mounted) {
        for (final row in res) {
          final u = (row['username'] ?? '').toString().trim().toLowerCase();
          final phone = (row['contact_number'] ?? '').toString().trim().replaceAll(RegExp(r'\D'), '');

          final matchesUser = userKey.isNotEmpty && u == userKey;
          final matchesPhone = phoneKey.isNotEmpty && phone.isNotEmpty && (phone == phoneKey || phone.endsWith(phoneKey));

          if (matchesUser || matchesPhone) {
            final f = Farmer(
              id: row['id']?.toString() ?? '',
              username: (row['username'] ?? '').toString().trim(),
              password: row['password']?.toString() ?? '',
              profileName: row['profile_name']?.toString() ?? u,
              barangay: row['barangay']?.toString() ?? '',
              contactNumber: row['contact_number']?.toString() ?? '',
              organization: row['organization']?.toString() ?? '',
              status: row['status']?.toString() ?? 'Active',
              employerName: row['employer_name']?.toString(),
              birthdate: row['birthday']?.toString() ?? row['birthdate']?.toString(),
              documentUrl: row['document_url']?.toString(),
              createdAt: row['created_at'] != null ? DateTime.tryParse(row['created_at'].toString()) : null,
              pendingEditJson: row['pending_edit_json']?.toString(),
              records: row['records'] != null ? List<String>.from(row['records']) : [],
            );
            setState(() {
              _directFarmer = f;
            });
            return;
          }
        }
      }
    } catch (e) {
      debugPrint('SettingsTab Supabase fetch error: $e');
    }
  }

  void _showPrivacyPolicy(BuildContext context) => showDialog(context: context, builder: (_) => const PrivacyPolicyDialog());

  void _showHowToUse(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final steps = [t.howTo1, t.howTo2, t.howTo3, t.howTo4, t.howTo5];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          const Icon(Icons.menu_book_rounded, color: AppColors.leaf),
          const SizedBox(width: 8),
          Flexible(child: Text(t.howToUse, style: const TextStyle(fontWeight: FontWeight.w900))),
        ]),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.leaf,
                    child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(steps[i], style: const TextStyle(height: 1.35))),
                ]),
              ),
          ]),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.leaf),
            onPressed: () => Navigator.pop(ctx),
            child: Text(t.close),
          ),
        ],
      ),
    );
  }

  void _showGlossary(BuildContext context) {
    final tl = isTl(context);
    final items = <(String, String, String, String)>[
      ('Heat index', 'Heat index', 'Gaano kainit ang pakiramdam ng katawan, kasama ang halumigmig. Mas mapanganib sa kalusugan kaysa sa temperatura lang.',
      'How hot it feels to the body, including humidity. More dangerous to health than temperature alone.'),
      ('Yugto ng tanim', 'Crop stages', 'Mga bahagi ng paglaki: pagsibol, paglaki ng dahon (vegetative), pamumulaklak, pamumunga, at anihan.',
      'Parts of growth: germination, vegetative growth, flowering, fruiting and harvest.'),
      ('Hektarya (ha)', 'Hectare (ha)', 'Sukat ng lupa na 10,000 metro kuwadrado (100 m x 100 m). Ang 1,000 sq m ay 0.1 ha.',
      'A land measure of 10,000 square meters (100 m x 100 m). 1,000 sq m is 0.1 ha.'),
      ('Basal na abono', 'Basal fertilizer', 'Abonong inilalagay sa pagtatanim o ilang araw pagkatapos, bago lumaki ang halaman.',
      'Fertilizer applied at planting or a few days later, before the plant grows.'),
      ('Pre-harvest interval', 'Pre-harvest interval', 'Bilang ng araw na dapat hintayin pagkatapos mag-spray bago anihin. Nakasulat ito sa label ng pestisidyo.',
      'Days to wait after spraying before harvest. It is printed on the pesticide label.'),
      ('IPM', 'IPM', 'Integrated Pest Management: unahin ang natural at pang-iwas na paraan, at kemikal lang bilang huling paraan.',
      'Integrated Pest Management: use natural and preventive methods first, chemicals only as a last resort.'),
      ('MAO / FPA', 'MAO / FPA', 'MAO: Municipal Agriculture Office ng Pagsanjan. FPA: Fertilizer and Pesticide Authority na nagrerehistro ng mga abono at pestisidyo.',
      'MAO: Pagsanjan Municipal Agriculture Office. FPA: Fertilizer and Pesticide Authority, which registers fertilizers and pesticides.'),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            children: [
              Text(tr(ctx, 'Paliwanag ng mga termino', 'Glossary'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              for (final g in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tl ? g.$1 : g.$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.leaf)),
                    const SizedBox(height: 2),
                    Text(tl ? g.$3 : g.$4, style: const TextStyle(fontSize: 13, height: 1.4)),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          const Icon(Icons.logout_rounded, color: Colors.redAccent),
          const SizedBox(width: 8),
          Text(t.logout),
        ]),
        content: Text(t.logoutConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red[700]),
            onPressed: () async {
              Navigator.pop(ctx);
              await widget.p.logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => FarmerLoginScreen(p: widget.p)),
                  (route) => false,
                );
              }
            },
            child: Text(t.logoutButton),
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: AppColors.leaf),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(value),
    );
  }

  Farmer _findCurrentFarmer(AccountService accountService, DashboardProvider p) {
    if (_directFarmer != null) return _directFarmer!;

    final username = (p.currentUsername ?? '').trim().toLowerCase();
    final phone = p.phoneNumber.trim().replaceAll(RegExp(r'\D'), '');

    for (final f in accountService.farmers) {
      final u = f.username.trim().toLowerCase();
      final pPhone = f.contactNumber.trim().replaceAll(RegExp(r'\D'), '');

      if ((username.isNotEmpty && u == username) ||
          (phone.isNotEmpty && pPhone.isNotEmpty && (pPhone == phone || pPhone.endsWith(phone)))) {
        return f;
      }
    }

    final String fallbackName = (p.profile?.name ?? '').trim().isNotEmpty
        ? p.profile!.name
        : (p.currentUsername ?? '');

    return Farmer(
      id: p.currentUsername ?? 'CURRENT',
      username: p.currentUsername ?? '',
      password: '',
      profileName: fallbackName,
      barangay: p.profile?.barangay ?? '',
      contactNumber: p.phoneNumber,
      organization: '',
      birthdate: null,
    );
  }

  void _showEditProfileDialog(BuildContext context, DashboardProvider p) {
    final accountService = Provider.of<AccountService>(context, listen: false);
    final currentFarmer = _findCurrentFarmer(accountService, p);

    final nameCtrl = TextEditingController(text: currentFarmer.profileName);
    final phoneCtrl = TextEditingController(text: currentFarmer.contactNumber);
    final bdayCtrl = TextEditingController(text: currentFarmer.birthdate ?? '');
    final passCtrl = TextEditingController();
    String selectedBrgy = AccountService.normalizeBarangay(currentFarmer.barangay);
    if (!AccountService.pagsanjanBarangays.contains(selectedBrgy)) {
      selectedBrgy = AccountService.pagsanjanBarangays.first;
    }
    String selectedOrg = currentFarmer.organization.trim().isEmpty ? 'Not Associated' : currentFarmer.organization;
    bool obscurePass = true;

    final allOrgs = <String>{
      'Choose Association',
      'Not Associated',
      if (selectedOrg.isNotEmpty) selectedOrg,
      ...accountService.getUniqueOrganizations(),
    }.toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFF166534).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.manage_accounts_rounded, color: Color(0xFF166534)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr(ctx, 'Baguhin ang Profile & Password', 'Edit Profile & Password'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Buong Pangalan', 'Full Name'),
                      prefixIcon: const Icon(Icons.badge_rounded, color: Color(0xFF166534)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: AccountService.pagsanjanBarangays.contains(selectedBrgy) ? selectedBrgy : AccountService.pagsanjanBarangays.first,
                    decoration: InputDecoration(
                      labelText: 'Barangay',
                      prefixIcon: const Icon(Icons.location_on_rounded, color: Color(0xFF166534)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: AccountService.pagsanjanBarangays.map((b) => DropdownMenuItem(value: b, child: Text(b, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                    onChanged: (val) => setDialogState(() => selectedBrgy = val ?? 'Biñan'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Numero ng Telepono', 'Phone Number'),
                      prefixIcon: const Icon(Icons.phone_android_rounded, color: Color(0xFF166534)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bdayCtrl,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Petsa ng Kaarawan (Birthday)', 'Birthday'),
                      prefixIcon: const Icon(Icons.cake_rounded, color: Color(0xFF166534)),
                      suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18, color: Color(0xFF166534)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onTap: () async {
                      final parsed = DateTime.tryParse(bdayCtrl.text) ?? DateTime(1990, 1, 1);
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: parsed,
                        firstDate: DateTime(1930),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          bdayCtrl.text = "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: allOrgs.contains(selectedOrg) ? selectedOrg : 'Not Associated',
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Samahan / Asosasyon', 'Association / Organization'),
                      prefixIcon: const Icon(Icons.groups_rounded, color: Color(0xFF166534)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: allOrgs.map((org) => DropdownMenuItem(
                      value: org,
                      child: Text(org, overflow: TextOverflow.ellipsis, maxLines: 1),
                    )).toList(),
                    onChanged: (val) => setDialogState(() => selectedOrg = val ?? 'Not Associated'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: obscurePass,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Bagong Password (Opsyonal)', 'New Password (Optional)'),
                      prefixIcon: const Icon(Icons.lock_rounded, color: Color(0xFF166534)),
                      suffixIcon: IconButton(
                        icon: Icon(obscurePass ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                        onPressed: () => setDialogState(() => obscurePass = !obscurePass),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      helperText: tr(ctx, 'Iwang blangko kung ayaw baguhin', 'Leave blank to keep current password'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'Kanselahin', 'Cancel'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(tr(ctx, 'I-submit sa MAO Admin', 'Submit to MAO Admin'), style: const TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () async {
                final newName = nameCtrl.text.trim();
                final newPhone = phoneCtrl.text.trim();
                final newBday = bdayCtrl.text.trim();
                final newPass = passCtrl.text.trim();

                if (newName.isEmpty) return;

                await accountService.requestProfileEdit(
                  farmerId: currentFarmer.id,
                  profileName: newName,
                  contactNumber: newPhone.isEmpty ? currentFarmer.contactNumber : newPhone,
                  barangay: selectedBrgy,
                  organization: selectedOrg,
                  birthdate: newBday.isEmpty ? (currentFarmer.birthdate ?? '1990-01-01') : newBday,
                  newPassword: newPass.isNotEmpty ? newPass : null,
                );

                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  showDialog(
                    context: context,
                    builder: (alertCtx) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      title: const Row(
                        children: [
                          Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 28),
                          SizedBox(width: 8),
                          Text('Kahilingan Naisumite!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        ],
                      ),
                      content: Text(
                        tr(context,
                            '⏳ Naisumite na sa MAO Admin sa Pagsanjan ang inyong kahilingan sa pagbabago ng profile. Kumpirmahin muna ito ng Admin bago mag-bago sa Supabase.',
                            '⏳ Your profile edit request has been submitted to the Pagsanjan MAO Admin for approval before taking effect.'),
                        style: const TextStyle(fontSize: 13.5, height: 1.4),
                      ),
                      actions: [
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF166534)),
                          onPressed: () => Navigator.pop(alertCtx),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final accountService = Provider.of<AccountService>(context);

    final currentFarmer = _findCurrentFarmer(accountService, widget.p);

    final name = currentFarmer.profileName.trim().isNotEmpty
        ? currentFarmer.profileName
        : (widget.p.currentUsername ?? tr(context, 'Magsasaka', 'Farmer'));
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'M';
    final hasPendingEdit = currentFarmer.pendingEditJson != null && currentFarmer.pendingEditJson!.isNotEmpty;

    final brgySub = currentFarmer.barangay.trim().isNotEmpty
        ? 'Brgy. ${currentFarmer.barangay}, Pagsanjan, Laguna'
        : 'Pagsanjan, Laguna';

    final contactAndOrgList = [
      if (currentFarmer.contactNumber.trim().isNotEmpty) currentFarmer.contactNumber,
      if (currentFarmer.organization.trim().isNotEmpty) currentFarmer.organization,
    ];
    final contactAndOrgText = contactAndOrgList.isNotEmpty
        ? contactAndOrgList.join(' · ')
        : tr(context, 'Walang karagdagang impormasyon', 'No additional details recorded');

    final bdayText = (currentFarmer.birthdate != null && currentFarmer.birthdate!.trim().isNotEmpty)
        ? currentFarmer.birthdate!
        : tr(context, 'Hindi Naitala', 'Not Specified');

    final dateRegText = currentFarmer.createdAt != null
        ? '${currentFarmer.createdAt!.year}-${currentFarmer.createdAt!.month.toString().padLeft(2, '0')}-${currentFarmer.createdAt!.day.toString().padLeft(2, '0')}'
        : tr(context, 'Mula sa Supabase Database', 'From Supabase Database');

    return AnimatedTabList(items: [
      TabHeader(title: t.appSettings, subtitle: t.appSettingsSub),
      const SizedBox(height: 16),

      if (hasPendingEdit) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(context,
                      '⏳ NAKABINBING KAHILINGAN SA PAGBABAGO NG PROFILE:\nNaisumite na ang iyong kahilingan sa pagbabago ng profile. Tinitingnan at a-a-kseptuhin pa ito ng MAO Admin bago pormal na magbago.',
                      '⏳ PENDING PROFILE UPDATE REQUEST:\nYour profile edit request has been submitted and is currently awaiting review and approval by the Pagsanjan MAO Admin.'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E), height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],

      // Profile Card
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: const Color(0xFF166534),
                child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: currentFarmer.status == 'Active' ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: currentFarmer.status == 'Active' ? const Color(0xFF166534) : const Color(0xFFD97706)),
                        ),
                        child: Text(
                          currentFarmer.status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: currentFarmer.status == 'Active' ? const Color(0xFF14532D) : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(brgySub, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                  const SizedBox(height: 2),
                  Text(contactAndOrgText, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF166534),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF166534), width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () => _showEditProfileDialog(context, widget.p),
                icon: const Icon(Icons.manage_accounts_rounded, size: 18),
                label: Text(
                  tr(context, 'Baguhin ang Profile / Password', 'Edit Profile / Change Password'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Column(children: [
          _info(Icons.account_circle_rounded, tr(context, 'Username / Account ID', 'Username / Account ID'), currentFarmer.username.isNotEmpty ? '@${currentFarmer.username}' : tr(context, 'N/A', 'N/A')),
          const Divider(height: 1, indent: 56),
          _info(Icons.cake_rounded, t.birthday, bdayText),
          if (currentFarmer.employerName != null && currentFarmer.employerName!.trim().isNotEmpty) ...[
            const Divider(height: 1, indent: 56),
            _info(Icons.person_pin_rounded, tr(context, 'May-ari ng Lupa / Employer', 'Landowner / Employer'), currentFarmer.employerName!),
          ],
          if (currentFarmer.documentUrl != null && currentFarmer.documentUrl!.trim().isNotEmpty) ...[
            const Divider(height: 1, indent: 56),
            _info(
              Icons.file_present_rounded,
              tr(context, 'Dokumento ng Rehistrasyon (RSBSA)', 'Registration Document (RSBSA)'),
              tr(context, 'Naaprubahan at Nakaugnay sa Supabase Database', 'Approved & Linked in Supabase Database'),
            ),
          ],
          const Divider(height: 1, indent: 56),
          _info(Icons.calendar_month_rounded, tr(context, 'Petsa ng Pagkakatala', 'Date Registered'), dateRegText),
          const Divider(height: 1, indent: 56),
          ListenableBuilder(
            listenable: FarmStore.instance,
            builder: (context, _) {
              final store = FarmStore.instance;
              final total = store.totalHa;
              final used = store.usedHa();
              final n = store.profiles.length;
              final sub = total == null
                  ? tr(context, 'Wala pang nailalagay sa DSS.', 'Not entered in DSS yet.')
                  : n == 0
                  ? tr(context, 'Wala pang tanim na na-save sa DSS.', 'No crops saved in DSS yet.')
                  : tr(context, 'Gamit na ${used.toStringAsFixed(2)} ha sa $n tanim', '${used.toStringAsFixed(2)} ha used by $n crop${n == 1 ? '' : 's'}');
              return ListTile(
                leading: const Icon(Icons.square_foot_rounded, color: AppColors.leaf),
                title: Text(t.landSize, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(total == null ? sub : '${total.toStringAsFixed(2)} ${t.hectares}\n$sub'),
                isThreeLine: total != null,
              );
            },
          ),
        ]),
      ),
      const SizedBox(height: 18),

      // Wika
      SectionTitle(icon: Icons.translate_rounded, text: tr(context, 'Wika', 'Language')),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Tagalog')),
                ButtonSegment(value: false, label: Text('English')),
              ],
              selected: {widget.p.isTagalog},
              onSelectionChanged: (s) => widget.p.setLanguage(s.first ? AppLanguage.tagalog : AppLanguage.english),
            ),
          ),
        ),
      ),
      const SizedBox(height: 18),

      // Display - laki ng teksto
      SectionTitle(
        icon: Icons.text_fields_rounded,
        text: t.displaySettings,
        subtitle: t.displaySettingsSub,
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.textSize, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<double>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 1.0, label: Text(t.textSizeNormal)),
                  ButtonSegment(value: 1.15, label: Text(t.textSizeLarge)),
                  ButtonSegment(value: 1.3, label: Text(t.textSizeXLarge)),
                ],
                selected: {widget.p.textScale},
                onSelectionChanged: (s) => widget.p.setTextScale(s.first),
              ),
            ),
            const SizedBox(height: 12),
            Text(t.textSizeSample, style: const TextStyle(color: Colors.black54)),
          ]),
        ),
      ),
      const SizedBox(height: 18),

      // Tulong at suporta
      SectionTitle(
        icon: Icons.support_agent_rounded,
        text: t.helpSupport,
        subtitle: t.helpSupportSub,
      ),
      Card(
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.menu_book_rounded, color: AppColors.leaf),
            title: Text(t.howToUse, style: const TextStyle(fontWeight: FontWeight.w800)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showHowToUse(context),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.spellcheck_rounded, color: AppColors.leaf),
            title: Text(tr(context, 'Paliwanag ng mga termino', 'Glossary'), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(tr(context, 'Heat index, yugto ng tanim at iba pa', 'Heat index, crop stages and more')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showGlossary(context),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.account_balance_rounded, color: AppColors.leaf),
            title: Text(t.contactOffice, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(t.contactOfficeSub),
            isThreeLine: true,
          ),
        ]),
      ),
      const SizedBox(height: 18),

      // Data at pinagkukunan
      SectionTitle(
        icon: Icons.source_rounded,
        text: tr(context, 'Data at pinagkukunan', 'Data and sources'),
        subtitle: tr(context, 'Saan galing ang mga numero at ano ang hangganan nito', 'Where the numbers come from and their limits'),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _SourceRow(Icons.cloud_rounded, tr(context, 'Panahon', 'Weather'), tr(context, 'Open-Meteo forecast. Tantiya lamang; para sa opisyal na babala, tingnan ang PAGASA.', 'Open-Meteo forecast. Estimates only; for official warnings, check PAGASA.')),
            _SourceRow(Icons.sell_rounded, tr(context, 'Presyo', 'Prices'), tr(context, 'Mula sa buwanang datos ng MAO kung mayroon; kung wala, tantiyang karaniwang presyo.', 'From monthly MAO data where available; otherwise a typical estimated price.')),
            _SourceRow(Icons.grass_rounded, tr(context, 'Abono at gastos', 'Fertilizer and cost'), tr(context, 'Tantiyang presyo ng abono sa Laguna at karaniwang gastos. Maaaring iba sa aktwal.', 'Estimated Laguna fertilizer prices and typical costs. May differ from actual.')),
            _SourceRow(Icons.bug_report_rounded, tr(context, 'Pestisidyo', 'Pesticides'), tr(context, 'Halimbawang aktibong sangkap lamang. Gumamit ng produktong rehistrado sa FPA at sundin ang label.', 'Example active ingredients only. Use FPA-registered products and follow the label.')),
            const SizedBox(height: 4),
            Text(
              tr(context, 'Ang ani, kita, mungkahing pananim at kalendaryo ay mga tantiya batay sa mga patakaran ng app, hindi garantiya. Kumpirmahin sa MAO ng Pagsanjan bago magdesisyon.',
                  'Yield, income, crop recommendations and the calendar are estimates from the app\'s rules, not guarantees. Confirm with the Pagsanjan MAO before deciding.'),
              style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),

      // Privacy
      SectionTitle(icon: Icons.privacy_tip_rounded, text: t.privacyPolicy),
      Card(
        color: AppColors.mint.withValues(alpha: 0.5),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.security_rounded, color: AppColors.leaf),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  t.privacySystemName,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text(
              t.privacySummary,
              style: const TextStyle(fontSize: 13, height: 1.4, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.leaf), backgroundColor: Colors.white),
                onPressed: () => _showPrivacyPolicy(context),
                icon: const Icon(Icons.description_rounded, color: AppColors.leaf, size: 18),
                label: Text(
                  t.readFullPolicy,
                  style: const TextStyle(color: AppColors.leaf, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),

      // Tungkol sa app
      SectionTitle(icon: Icons.info_outline_rounded, text: t.aboutApp),
      Card(
        child: ListTile(
          leading: const PagriLogo(height: 32),
          title: const Text('PAGRI', style: TextStyle(fontWeight: FontWeight.w900)),
          subtitle: Text('${t.appSubtitle}\n${t.appVersion}'),
          isThreeLine: true,
        ),
      ),
      const SizedBox(height: 18),

      // Log out
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red[700],
            side: BorderSide(color: Colors.red[200]!),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () => _confirmLogout(context),
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: Text(t.logout, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      ),
      const SizedBox(height: 24),
    ]);
  }
}

class _SourceRow extends StatelessWidget {
  final IconData icon;
  final String title, body;
  const _SourceRow(this.icon, this.title, this.body);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppColors.leaf),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            const SizedBox(height: 1),
            Text(body, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.35)),
          ]),
        ),
      ]),
    );
  }
}